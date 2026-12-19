///|
/// Sieve (RFC 5228) mail filtering scripts as a `Mode[State]`.
///
/// A script is a list of commands: an identifier, arguments (strings,
/// numbers, `:tags` and `[...]` string lists), tests, then `;` or a
/// `{ ... }` block. Control commands are keywords and the other commands
/// and tests are functions. Block comments, quoted strings and `text:`
/// strings may span lines, which is what the state holds.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("sieve", initial=Code, tokenize_line~)
}

///|
/// The Sieve mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `/* */` comment.
  Comment
  /// Inside a quoted string.
  Quoted
  /// Inside a `text:` string, which ends at a line holding only `.`.
  Text
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let constant : @syntax.Tag = @syntax.Tag::new(Variable)
  .add(Readonly)
  .add(Builtin)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// The tag of an identifier: a command or a test.
fn identifier(word : StringView) -> @syntax.Tag {
  match word.to_lower() {
    "if"
    | "elsif"
    | "else"
    | "require"
    | "stop"
    | "return"
    | "break"
    | "foreverypart"
    | "not"
    | "allof"
    | "anyof" => keyword
    "true" | "false" => constant
    _ => function
  }
}

///|
/// The end of a `/* */` comment from `from`, or `None` when it runs to the
/// end of the line.
fn comment_end(line : StringView, from : Int32) -> Int32? {
  for i = from; i + 1 < line.length(); i = i + 1 {
    if line[i] == '*' && line[i + 1] == '/' {
      return Some(i + 2)
    }
  }
  None
}

///|
/// String text from `at` to `end`, with `${name}` variable references
/// (RFC 5229) typed apart.
fn text(
  line : StringView,
  at : Int32,
  end : Int32,
  sink : @syntax.TokenSink,
) -> Unit {
  for at = at, view = line[at:end] {
    lexmatch view {
      re"^$" => break
      (re"^\$[{][A-Za-z0-9_.]+[}]" as s, after=rest) => {
        sink.push(at, at + s.length(), variable)
        continue at + s.length(), rest
      }
      (re"^\$|^[^$]+" as s, after=rest) => {
        sink.push(at, at + s.length(), string)
        continue at + s.length(), rest
      }
    }
  }
}

///|
/// The tokens of a quoted string from `at`, up to and including the
/// closing quote. Returns where it ends, or `None` at the end of the line.
fn quoted(line : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32? {
  for at = at, view = line[at:] {
    lexmatch view {
      re"^$" => break None
      (re"^\\.?" as s, after=rest) => {
        sink.push(at, at + s.length(), escape)
        continue at + s.length(), rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        break Some(at + 1)
      }
      (re"^[^\\\"]+" as s, after=rest) => {
        text(line, at, at + s.length(), sink)
        continue at + s.length(), rest
      }
    }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Comment =>
      match comment_end(line, 0) {
        Some(end) => {
          sink.push(0, end, comment)
          end
        }
        None => {
          sink.push(0, line.length(), comment)
          return Comment
        }
      }
    Quoted =>
      match quoted(line, 0, sink) {
        Some(end) => end
        None => return Quoted
      }
    Text => {
      if line == "." {
        sink.push(0, 1, string)
        return Code
      }
      // A line of the text starting with `.` has it doubled.
      let from = if line is ['.', '.', ..] {
        sink.push(0, 1, escape)
        1
      } else {
        0
      }
      text(line, from, line.length(), sink)
      return Text
    }
  }
  for at = start, view = line[start:] {
    lexmatch view {
      re"^$" => break Code
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#", after=_) => {
        sink.push(at, line.length(), comment)
        break Code
      }
      (re"^/[*]", after=_) =>
        match comment_end(line, at + 2) {
          Some(end) => {
            sink.push(at, end, comment)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), comment)
            break Comment
          }
        }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        match quoted(line, at + 1, sink) {
          Some(end) => continue end, line[end:]
          None => break Quoted
        }
      }
      (re"^[Tt][Ee][Xx][Tt]:" as s, after=rest) => {
        // `text:`, in any case; only spaces and a `#` comment may follow.
        let end = at + s.length()
        sink.push(at, end, string)
        lexmatch rest {
          (re"^[ \t]*" as spaces, after=rest) => {
            let from = end + spaces.length()
            if rest is ['#', ..] {
              sink.push(from, line.length(), comment)
            } else {
              sink.push(from, line.length(), invalid)
            }
          }
        }
        break Text
      }
      (re"^[0-9]+[KMGkmg]?" as s, after=rest) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^:[A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        sink.push(at, at + s.length(), attribute)
        continue at + s.length(), rest
      }
      (re"^[A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        sink.push(at, at + s.length(), identifier(s))
        continue at + s.length(), rest
      }
      (re"^[\[\](){},;]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, invalid)
        continue end, rest
      }
    }
  }
}
