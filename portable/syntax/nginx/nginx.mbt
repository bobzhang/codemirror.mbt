///|
/// NGINX configuration as a `Mode[State]`.
///
/// A configuration is a list of statements: a directive name, its
/// arguments, then `;` or a `{ ... }` block. The first word of a statement
/// is a keyword and the rest are arguments. Arguments may span lines, and
/// so may quoted strings, which is the whole of the state.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("nginx", initial=Head, tokenize_line~)
}

///|
/// The NGINX mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next line starts.
#derive(Eq, Hash, Debug)
enum State {
  /// At the start of a statement: the next word is a directive name.
  Head
  /// Among a directive's arguments.
  Args
  /// Inside a string opened by this quote on an earlier line.
  Quoted(UInt16)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let constant : @syntax.Tag = @syntax.Tag::new(Variable)
  .add(Readonly)
  .add(Builtin)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// The tag of a bare argument word, or `None` for plain text such as a
/// path or a host name.
fn argument(word : StringView) -> @syntax.Tag? {
  lexmatch word {
    re"^[0-9]+(?:\.[0-9]+)?[a-zA-Z%]?$" => Some(number)
    re"^(?:on|off)$" => Some(constant)
    // Comparisons and file tests in `if (...)`.
    re"^(?:[~!=][~!=*]*|!?-[fdex])$" => Some(operator)
    _ => None
  }
}

///|
fn is_name(word : StringView) -> Bool {
  lexmatch word {
    re"^[a-zA-Z_][a-zA-Z0-9_]*$" => true
    _ => false
  }
}

///|
/// The tokens of a quoted string from `at`, up to and including the
/// closing `quote`. Returns where the string ends and whether it closed.
fn quoted(
  view : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  for at = at, view = view {
    lexmatch view {
      re"^$" => break (at, false)
      (re"^\\." as s, after=rest) => {
        sink.push(at, at + s.length(), escape)
        continue at + s.length(), rest
      }
      (re"^\$(?:[{][a-zA-Z0-9_]+[}]|[a-zA-Z0-9_]+)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, variable)
        continue end, rest
      }
      (re"^[^\\$\"']+|^." as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, string)
        if s.length() == 1 && s[0] == quote {
          break (end, true)
        }
        continue end, rest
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
  let (start, state) = match state {
    Quoted(quote) =>
      match quoted(line, 0, quote, sink) {
        (end, true) => (end, Args)
        (_, false) => return state
      }
    _ => (0, state)
  }
  // Parentheses group an `if` condition; elsewhere they are part of a
  // word, as in the regex of `rewrite ^/(.*)$ /x;`.
  let mut condition = false
  for at = start, view = line[start:], state = state {
    lexmatch view {
      re"^$" => break state
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest, state
      (re"^#.*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest, state
      }
      (re"^[;{}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        condition = false
        continue at + 1, rest, Head
      }
      (re"^[\"']", after=rest) => {
        let quote = line[at]
        sink.push(at, at + 1, string)
        match quoted(rest, at + 1, quote, sink) {
          (end, true) => continue end, line[end:], Args
          (_, false) => break Quoted(quote)
        }
      }
      (re"^\$(?:[{][a-zA-Z0-9_]+[}]|[a-zA-Z0-9_]+)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, variable)
        continue end, rest, Args
      }
      _ => {
        if condition && line[at] is ('(' | ')') {
          sink.push(at, at + 1, punctuation)
          continue at + 1, view[1:], state
        }
        let end = word_end(line, at, condition)
        let word = line[at:end]
        match state {
          Head if is_name(word) => {
            sink.push(at, end, keyword)
            condition = word == "if"
          }
          Head => ()
          _ =>
            // A word glued to a variable, as in `/path/$uri`, is a path.
            if (at == 0 || line[at - 1] != '}') &&
              (end == line.length() || line[end] != '$') &&
              argument(word) is Some(tag) {
              sink.push(at, end, tag)
            }
        }
        continue end, line[end:], Args
      }
    }
  }
}

///|
/// The end of the bare word at `from`, which stops at parentheses only in
/// an `if` condition. A `$` that starts no variable is part of the word.
fn word_end(line : StringView, from : Int32, condition : Bool) -> Int32 {
  let mut end = from
  while end < line.length() {
    match line[end] {
      ' ' | '\t' | ';' | '{' | '}' | '"' | '\'' => break
      '(' | ')' if condition => break
      '$' if end > from &&
        end + 1 < line.length() &&
        line[end + 1] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '{') =>
        break
      _ => end += 1
    }
  }
  if end == from {
    from + 1
  } else {
    end
  }
}
