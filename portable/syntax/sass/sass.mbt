///|
/// Sass, the indented syntax, as a `Mode[State]`.
///
/// Each line is one statement, recognized by how it starts: an at-rule
/// (`@if`, `@include`), a mixin shorthand (`=name`, `+name`), a variable
/// (`$name:`), a property (`name: value` or `:name value`), or else a
/// selector. A comment (`//` or `/*`) runs over the lines indented deeper
/// than it, which is the only thing the state remembers.
///
/// The tags follow the CSS mode: at-rules and `!important` are keywords,
/// class, id and placeholder selectors are meta, element selectors tags,
/// pseudo-classes types, value keywords and hex colors constants
/// (`variable+builtin+readonly`), and `#{}` interpolation punctuation.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("sass", initial=Code, tokenize_line~)
}

///|
/// The Sass mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// In a comment that started at this column: lines indented deeper
  /// continue it.
  Comment(Int32)
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let function_declaration : @syntax.Tag = function.add(Declaration)

///|
/// A value keyword such as `solid`, `auto` or `red`, and a `#hex` color.
let atom : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let pseudo : @syntax.Tag = @syntax.Tag::new(Type)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0x80
}

///|
fn is_name(c : UInt16) -> Bool {
  is_name_start(c) || is_digit(c) || c == '-'
}

///|
priv struct Lexer {
  line : StringView
  sink : @syntax.TokenSink
}

///|
fn Lexer::skip_spaces(self : Lexer, from : Int32) -> Int32 {
  let mut i = from
  while i < self.line.length() && is_space(self.line[i]) {
    i += 1
  }
  i
}

///|
/// The end of a CSS identifier at `at` (`-` prefixes allowed), or `at`.
fn Lexer::name_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  let n = line.length()
  let mut i = at
  while i < n && line[i] == '-' {
    i += 1
  }
  guard i < n && is_name_start(line[i]) else { return at }
  while i < n && is_name(line[i]) {
    i += 1
  }
  i
}

///|
/// The end of a number and its unit at `at`, or `at`.
fn Lexer::number_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  let n = line.length()
  let mut i = at
  if i < n && line[i] is ('+' | '-') {
    i += 1
  }
  let digits = i
  while i < n && is_digit(line[i]) {
    i += 1
  }
  if i + 1 < n && line[i] == '.' && is_digit(line[i + 1]) {
    i += 1
    while i < n && is_digit(line[i]) {
      i += 1
    }
  }
  guard i > digits else { return at }
  if i < n && line[i] == '%' {
    return i + 1
  }
  let unit = self.name_end(i)
  if unit > i && line[i] != '-' {
    unit
  } else {
    i
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let lexer = Lexer::{ line, sink, }
  let start = lexer.skip_spaces(0)
  if start == line.length() {
    return state
  }
  if state is Comment(column) && start > column {
    sink.push(start, line.length(), comment)
    return state
  }
  lexer.statement(start)
}

///|
/// The statement starting at `start`.
fn Lexer::statement(self : Lexer, start : Int32) -> State {
  let line = self.line
  let n = line.length()
  let sink = self.sink
  let rest = line[start:]
  if rest is ['/', '/' | '*', ..] {
    sink.push(start, n, comment)
    if rest is ['/', '*', ..] && rest[2:].contains("*/") {
      return Code
    }
    return Comment(start)
  }
  match line[start] {
    '@' => {
      let end = self.name_end(start + 1)
      sink.push(start, end, keyword)
      let word = line[start + 1:end]
      let next = self.skip_spaces(end)
      match word {
        "mixin" | "function" => {
          let name = self.name_end(next)
          sink.push(next, name, function_declaration)
          self.value(name, n)
        }
        "include" => {
          let name = self.name_end(next)
          sink.push(next, name, function)
          self.value(name, n)
        }
        "extend" | "at-root" => self.selector(next, n)
        _ => self.value(next, n)
      }
    }
    '=' | '+' if self.name_end(start + 1) > start + 1 => {
      let end = self.name_end(start + 1)
      sink.push(start, start + 1, keyword)
      sink.push(
        start + 1,
        end,
        if line[start] == '=' {
          function_declaration
        } else {
          function
        },
      )
      self.value(end, n)
    }
    '$' if self.name_end(start + 1) > start + 1 => {
      let end = self.name_end(start + 1)
      let colon = self.skip_spaces(end)
      if colon < n && line[colon] == ':' {
        sink.push(start, end, declaration)
        sink.push(colon, colon + 1, punctuation)
        self.value(colon + 1, n)
      } else {
        self.value(start, n)
      }
    }
    // `:name value`, the old property syntax.
    ':' if self.name_end(start + 1) > start + 1 &&
      self.skip_spaces(self.name_end(start + 1)) > self.name_end(start + 1) => {
      let end = self.name_end(start + 1)
      sink.push(start, start + 1, punctuation)
      sink.push(start + 1, end, property)
      self.value(end, n)
    }
    _ => {
      // `name: value`: a colon followed by a space or the line end.
      let end = self.name_end(start)
      if end > start {
        let colon = self.skip_spaces(end)
        if colon < n &&
          line[colon] == ':' &&
          (colon + 1 == n || is_space(line[colon + 1])) {
          sink.push(start, end, property)
          sink.push(colon, colon + 1, punctuation)
          self.value(colon + 1, n)
          return Code
        }
      }
      self.selector(start, n)
    }
  }
  Code
}

///|
/// `#{...}` at `at`: returns its end.
fn Lexer::interpolation(self : Lexer, at : Int32, to : Int32) -> Int32 {
  self.sink.push(at, at + 2, punctuation)
  let mut depth = 0
  let mut close = at + 2
  while close < to {
    match self.line[close] {
      '{' => depth += 1
      '}' if depth == 0 => break
      '}' => depth -= 1
      _ => ()
    }
    close += 1
  }
  self.value(at + 2, close)
  if close < to {
    self.sink.push(close, close + 1, punctuation)
    close + 1
  } else {
    close
  }
}

///|
/// A quoted string at `at`, with interpolation. Returns its end.
fn Lexer::string(self : Lexer, at : Int32, to : Int32) -> Int32 {
  let line = self.line
  let quote = line[at]
  let mut i = at + 1
  let mut run = at
  while i < to {
    let c = line[i]
    if c == '\\' {
      i += 2
      continue
    }
    if c == quote {
      i += 1
      break
    }
    if c == '#' && i + 1 < to && line[i + 1] == '{' {
      self.sink.push(run, i, string)
      i = self.interpolation(i, to)
      run = i
      continue
    }
    i += 1
  }
  let end = if i > to { to } else { i }
  self.sink.push(run, end, string)
  end
}

///|
/// A selector over `from..to`.
fn Lexer::selector(self : Lexer, from : Int32, to : Int32) -> Unit {
  let line = self.line
  let sink = self.sink
  let mut i = from
  while i < to {
    let c = line[i]
    let next : UInt16 = if i + 1 < to { line[i + 1] } else { 0 }
    match c {
      ' ' | '\t' => i += 1
      '/' if next == '/' => {
        sink.push(i, to, comment)
        return
      }
      '/' if next == '*' => {
        let end = match line[i + 2:to].find("*/") {
          Some(offset) => i + 2 + offset + 2
          None => to
        }
        sink.push(i, end, comment)
        i = end
      }
      '#' if next == '{' => i = self.interpolation(i, to)
      '.' | '#' | '%' if self.name_end(i + 1) > i + 1 => {
        let end = self.name_end(i + 1)
        sink.push(i, end, meta)
        i = end
      }
      ':' => {
        let mut start = i + 1
        if start < to && line[start] == ':' {
          start += 1
        }
        let end = self.name_end(start)
        sink.push(i, end, pseudo)
        i = if end > i { end } else { i + 1 }
      }
      '&' => {
        sink.push(i, i + 1, atom)
        i += 1
      }
      '*' => {
        sink.push(i, i + 1, tag)
        i += 1
      }
      '[' => {
        let mut close = i + 1
        while close < to && line[close] != ']' {
          close += 1
        }
        sink.push(i, i + 1, punctuation)
        let name = self.name_end(i + 1)
        sink.push(i + 1, name, attribute)
        let mut j = name
        while j < close {
          if line[j] is ('"' | '\'') {
            j = self.string(j, close)
          } else if line[j] is ('=' | '~' | '|' | '^' | '$' | '*') {
            sink.push(j, j + 1, operator)
            j += 1
          } else {
            let end = self.name_end(j)
            if end > j {
              sink.push(j, end, string)
              j = end
            } else {
              j += 1
            }
          }
        }
        sink.push(close, if close < to { close + 1 } else { to }, punctuation)
        i = close + 1
      }
      ',' | '(' | ')' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      '>' | '+' | '~' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      _ => {
        let end = self.name_end(i)
        if end > i {
          sink.push(i, end, tag)
          i = end
        } else {
          let stop = self.number_end(i)
          if stop > i {
            // A keyframe selector such as `50%`.
            sink.push(i, stop, number)
            i = stop
          } else {
            i += 1
          }
        }
      }
    }
  }
}

///|
/// A value or expression over `from..to`.
fn Lexer::value(self : Lexer, from : Int32, to : Int32) -> Unit {
  let line = self.line
  let sink = self.sink
  let mut i = from
  while i < to {
    let c = line[i]
    let next : UInt16 = if i + 1 < to { line[i + 1] } else { 0 }
    match c {
      ' ' | '\t' => i += 1
      '/' if next == '/' => {
        sink.push(i, to, comment)
        return
      }
      '/' if next == '*' => {
        let end = match line[i + 2:to].find("*/") {
          Some(offset) => i + 2 + offset + 2
          None => to
        }
        sink.push(i, end, comment)
        i = end
      }
      '#' if next == '{' => i = self.interpolation(i, to)
      '#' => {
        let mut end = i + 1
        while end < to && line[end] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
          end += 1
        }
        sink.push(i, end, atom)
        i = end
      }
      '"' | '\'' => i = self.string(i, to)
      '$' if self.name_end(i + 1) > i + 1 => {
        let end = self.name_end(i + 1)
        sink.push(i, end, variable)
        i = end
      }
      '!' if self.name_end(i + 1) > i + 1 => {
        let end = self.name_end(i + 1)
        sink.push(i, end, keyword)
        i = end
      }
      '&' => {
        sink.push(i, i + 1, atom)
        i += 1
      }
      '(' | ')' | ',' | ':' | ';' | '{' | '}' | '[' | ']' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      '.' if self.name_end(i + 1) > i + 1 => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ if self.number_end(i) > i &&
        (!(c is ('+' | '-')) || i == from || !is_name(line[i - 1])) => {
        let end = self.number_end(i)
        sink.push(i, end, number)
        i = end
      }
      _ if self.name_end(i) > i => {
        let end = self.name_end(i)
        let word = line[i:end]
        if end < to && line[end] == '(' {
          sink.push(i, end, function)
          if word == "url" {
            i = self.url(end, to)
            continue
          }
        } else if end < to &&
          line[end] == '.' &&
          self.name_end(end + 1) > end + 1 {
          // A module namespace: `math.div`.
          sink.push(i, end, variable)
        } else if word is ("and" | "or" | "not") {
          sink.push(i, end, operator)
        } else if word
          is ("if" | "in" | "from" | "through" | "to" | "as" | "with") {
          sink.push(i, end, keyword)
        } else {
          sink.push(i, end, atom)
        }
        i = end
      }
      '=' | '<' | '>' | '+' | '-' | '*' | '/' | '%' => {
        let mut end = i + 1
        while end < to && line[end] == '=' {
          end += 1
        }
        sink.push(i, end, operator)
        i = end
      }
      _ => i += 1
    }
  }
}

///|
/// The argument of `url(` at `at`: a quoted or bare string. Returns the end.
fn Lexer::url(self : Lexer, at : Int32, to : Int32) -> Int32 {
  let line = self.line
  self.sink.push(at, at + 1, punctuation)
  let start = self.skip_spaces(at + 1)
  if start < to && line[start] is ('"' | '\'') {
    return self.string(start, to)
  }
  let mut close = start
  while close < to && line[close] != ')' {
    close += 1
  }
  self.sink.push(start, close, string)
  close
}
