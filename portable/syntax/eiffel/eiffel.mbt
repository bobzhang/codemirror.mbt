///|
/// Eiffel as a `Mode[State]`. Two kinds of string span lines: a verbatim
/// string `"[ ... ]"` (or `"{ ... }"`, optionally with an identifier
/// between the quote and the bracket), and a quoted string that ends a line
/// with `%` and resumes after a `%` on the next. Keywords compare
/// case-insensitively, as Eiffel does.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("eiffel", initial=Code, tokenize_line~)
}

///|
/// The Eiffel mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
pub enum State {
  /// Ordinary code.
  Code
  /// A quoted string continued with `%` at the line end.
  Continued
  /// A verbatim string, closed by a line whose text is `closer`, such as
  /// `]"` or `]xyz"`.
  Verbatim(closer~ : String)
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
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
/// The reserved words, lowercased. `Current`, `Result` and `Precursor` are
/// entities, not keywords.
fn is_keyword(word : String) -> Bool {
  word
  is ("across"
  | "agent"
  | "alias"
  | "all"
  | "and"
  | "as"
  | "assign"
  | "attached"
  | "attribute"
  | "check"
  | "class"
  | "convert"
  | "create"
  | "creation"
  | "debug"
  | "deferred"
  | "detachable"
  | "do"
  | "else"
  | "elseif"
  | "end"
  | "ensure"
  | "expanded"
  | "export"
  | "external"
  | "false"
  | "feature"
  | "from"
  | "frozen"
  | "if"
  | "implies"
  | "indexing"
  | "infix"
  | "inherit"
  | "inspect"
  | "invariant"
  | "is"
  | "like"
  | "local"
  | "loop"
  | "not"
  | "note"
  | "obsolete"
  | "old"
  | "once"
  | "only"
  | "or"
  | "prefix"
  | "redefine"
  | "reference"
  | "rename"
  | "require"
  | "rescue"
  | "retry"
  | "select"
  | "separate"
  | "some"
  | "strip"
  | "then"
  | "true"
  | "undefine"
  | "unique"
  | "until"
  | "variant"
  | "void"
  | "when"
  | "xor")
}

///|
fn is_entity(word : String) -> Bool {
  word is ("current" | "result" | "precursor")
}

///|
/// Tokenize the text of a quoted string from `at`, after its opening quote
/// or a continuation `%`. Returns where it closed, or `None` when it runs to
/// the line end; `continued` is then whether the line ended with `%`.
fn string_body(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32?, Bool) {
  for i = at; i < line.length(); {
    match line[i] {
      '"' => {
        sink.push(i, i + 1, string)
        return (Some(i + 1), false)
      }
      '%' => {
        if i + 1 == line.length() || line[i + 1:].trim(chars=" \t") == "" {
          // `%` at the line end continues the string on the next line.
          sink.push(i, line.length(), string)
          return (None, true)
        }
        let end = lexmatch line[i:] {
          (re"^%/[0-9]+/" as s, after=_) => i + s.length()
          (re"^%/0[xX][0-9a-fA-F]+/" as s, after=_) => i + s.length()
          _ => i + 2
        }
        sink.push(i, end, escape)
        continue end
      }
      _ => {
        sink.push(i, i + 1, string)
        continue i + 1
      }
    }
  }
  (None, false)
}

///|
/// The leading blanks of `line`.
fn indent(line : StringView) -> Int32 {
  for i in 0..<line.length() {
    if !(line[i] is (' ' | '\t')) {
      return i
    }
  }
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut start = 0
  match state {
    Verbatim(closer~) => {
      let at = indent(line)
      if line[at:].has_prefix(closer) {
        let end = at + closer.length()
        sink.push(at, end, string)
        start = end
      } else {
        sink.push(0, line.length(), string)
        return state
      }
    }
    Continued => {
      let at = indent(line)
      // The continuation resumes after a `%`; without one the string ended.
      if at < line.length() && line[at] == '%' {
        sink.push(at, at + 1, string)
        match string_body(line, at + 1, sink) {
          (Some(end), _) => start = end
          (None, true) => return Continued
          (None, false) => return Code
        }
      }
    }
    Code => ()
  }
  for at = start, view = line[start:] {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^--.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      // A verbatim string opens at the end of a line.
      (re"^\"([^\"\[\]{}]*)([\[{])[ \t]*$" as s, after=_) => {
        sink.push(at, at + s.length(), string)
        let mut bracket = 1
        while !(view[bracket] is ('[' | '{')) {
          bracket += 1
        }
        let id = view[1:bracket].to_owned()
        let close = if view[bracket] == '[' { "]" } else { "}" }
        return Verbatim(closer=close + id + "\"")
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        match string_body(line, at + 1, sink) {
          (Some(end), _) => continue end, line[end:]
          (None, true) => return Continued
          (None, false) => break
        }
      }
      (re"^'(?:%/[0-9]+/|%.|[^'%])'" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, at + 1, string)
        // `'%N'`: the escape between the quotes.
        let tag = if line[at + 1] == '%' { escape } else { string }
        sink.push(at + 1, end - 1, tag)
        sink.push(end - 1, end, string)
        continue end, rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|0[cC][0-7_]+|[0-9][0-9_]*\.[0-9_]*(?:[eE][+\-]?[0-9]+)?|\.[0-9][0-9_]*(?:[eE][+\-]?[0-9]+)?|[0-9][0-9_]*)" as s,
        after=rest,
      ) => {
        // `1..3` is an interval, not `1.`.
        let size = if s.has_suffix(".") && rest is ['.', ..] {
          s.length() - 1
        } else {
          s.length()
        }
        sink.push(at, at + size, number)
        continue at + size, view[size:]
      }
      (re"^[A-Za-z][A-Za-z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        let word = s.to_owned().to_lower()
        let after_dot = at > 0 && line[at - 1] == '.'
        let tag = if after_dot {
          property
        } else if is_keyword(word) {
          keyword
        } else if is_entity(word) {
          variable.add(Builtin)
        } else if s.to_owned().to_upper() == s.to_owned() &&
          s[0] is ('A'..<='Z') {
          // Class names are written in capitals.
          type_
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^(?:<<|>>)" as s, after=rest) => {
        sink.push(at, at + s.length(), punctuation)
        continue at + s.length(), rest
      }
      (
        re"^(?:[\|]\.\.[\|]|:=|\?=|/=|/~|<=|>=|//|\\\\|\.\.|[=~<>+\-*/\^])" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), operator)
        continue at + s.length(), rest
      }
      (re"^[()\[\]{},;:.!]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
  Code
}
