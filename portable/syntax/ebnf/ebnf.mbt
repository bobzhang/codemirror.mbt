///|
/// EBNF in its common notations (ISO 14977, W3C, and the yacc-like forms
/// CodeMirror's mode accepted) as a `Mode[State]`.
///
/// Strings, comments (`(* *)`, `/* */`, `//`) and character classes
/// (`[a-z]`) are lexed; a rule name before `=`, `::=`, `:=` or `:` is a
/// declaration and other names are references. yacc's `%token`, `%%`,
/// `$$` and `$1` are directives and built-in variables. Only block comments
/// continue past a line end, and CodeMirror's character classes did too.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("ebnf", initial=Code, tokenize_line~)
}

///|
/// The EBNF mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `(* ... *)`.
  ParenComment
  /// Inside `/* ... */`.
  SlashComment
  /// Inside a `[...]` character class.
  CharacterClass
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
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-')
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The rest of a block comment from `start`, closed by `close`, which is
/// looked for from `from` (after the opener, on the comment's first line).
fn block_comment(
  line : StringView,
  start : Int32,
  from : Int32,
  close : String,
  sink : @syntax.TokenSink,
) -> Int32? {
  match line[from:].find(close) {
    Some(i) => {
      let end = from + i + 2
      sink.push(start, end, comment)
      Some(end)
    }
    None => {
      sink.push(start, line.length(), comment)
      None
    }
  }
}

///|
/// The rest of a character class from `start`, through its `]`.
fn character_class(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  let mut i = start
  let mut run = start
  while i < line.length() {
    match line[i] {
      ']' => {
        sink.push(run, i, regexp)
        sink.push(i, i + 1, punctuation)
        return Some(i + 1)
      }
      '\\' if i + 1 < line.length() => {
        sink.push(run, i, regexp)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
      }
      _ => i += 1
    }
  }
  sink.push(run, line.length(), regexp)
  None
}

///|
/// A quoted terminal from `start`, its opening quote; quotes end at the
/// line end.
fn terminal(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let quote = line[start]
  let mut i = start + 1
  let mut run = start
  while i < line.length() {
    let c = line[i]
    if c == quote {
      sink.push(run, i + 1, string)
      return i + 1
    }
    if c == '\\' && i + 1 < line.length() {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
      continue
    }
    i += 1
  }
  sink.push(run, line.length(), string)
  line.length()
}

///|
/// Whether a rule definition follows a name: `=`, `::=`, `:=` or `:`.
fn defines(rest : StringView) -> Bool {
  match rest {
    ['=', '=', ..] => false
    ['=', ..] | [':', ':', '=', ..] | [':', '=', ..] | [':', ..] => true
    _ => false
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = match state {
    Code => 0
    ParenComment =>
      match block_comment(line, 0, 0, "*)", sink) {
        Some(end) => end
        None => return state
      }
    SlashComment =>
      match block_comment(line, 0, 0, "*/", sink) {
        Some(end) => end
        None => return state
      }
    CharacterClass =>
      match character_class(line, 0, sink) {
        Some(end) => end
        None => return state
      }
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '(' if i + 1 < n && line[i + 1] == '*' =>
        match block_comment(line, i, i + 2, "*)", sink) {
          Some(end) => i = end
          None => return ParenComment
        }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match block_comment(line, i, i + 2, "*/", sink) {
          Some(end) => i = end
          None => return SlashComment
        }
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '"' | '\'' | '`' => i = terminal(line, i, sink)
      '[' => {
        sink.push(i, i + 1, punctuation)
        match character_class(line, i + 1, sink) {
          Some(end) => i = end
          None => return CharacterClass
        }
      }
      '%' if i + 1 < n && line[i + 1] == '%' => {
        sink.push(i, i + 2, meta)
        i += 2
      }
      '%' if i + 1 < n && line[i + 1] is ('a'..<='z' | 'A'..<='Z') => {
        let mut j = i + 1
        while j < n && line[j] is ('a'..<='z' | 'A'..<='Z') {
          j += 1
        }
        sink.push(i, j, keyword)
        i = j
      }
      '$' if i + 1 < n && line[i + 1] == '$' => {
        sink.push(i, i + 2, builtin_variable)
        i += 2
      }
      '$' if i + 1 < n && line[i + 1] is ('0'..<='9') => {
        let mut j = i + 1
        while j < n && line[j] is ('0'..<='9') {
          j += 1
        }
        sink.push(i, j, builtin_variable)
        i = j
      }
      '<' if line[i:] is ['<', '<', ..] =>
        lexmatch line[i:] {
          (re"^<<[a-zA-Z_]+>>" as s, after=_) => {
            sink.push(i, i + s.length(), builtin_variable)
            i += s.length()
          }
          _ => {
            sink.push(i, i + 1, operator)
            i += 1
          }
        }
      '0'..<='9' => {
        let mut j = i
        while j < n && line[j] is ('0'..<='9') {
          j += 1
        }
        sink.push(i, j, number)
        i = j
      }
      'a'..<='z' | 'A'..<='Z' | '_' => {
        let mut j = i + 1
        while j < n && is_word(line[j]) {
          j += 1
        }
        let tag = if line[i:j] == "return" {
          keyword
        } else if defines(line[skip_spaces(line, j):]) {
          variable.add(Declaration)
        } else {
          variable
        }
        sink.push(i, j, tag)
        i = j
      }
      ':' if line[i:] is [':', ':', '=', ..] => {
        sink.push(i, i + 3, operator)
        i += 3
      }
      ':' if line[i:] is [':', '=', ..] => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '='
      | ':'
      | '|'
      | '/'
      | '*'
      | '+'
      | '?'
      | '-'
      | '!'
      | '^'
      | '\\'
      | ','
      | '&'
      | '~' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      ';' | '.' | '(' | ')' | '{' | '}' | ']' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
  Code
}
