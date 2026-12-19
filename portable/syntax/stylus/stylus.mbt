///|
/// Stylus as a `Mode[State]` with one line of lookahead.
///
/// Stylus makes braces, colons and semicolons optional, so a line alone
/// does not say whether it is a selector or a declaration: `ul li` and
/// `margin 0` look alike. A line followed by a deeper-indented line opens
/// a block, so it is a selector (or a mixin definition); the mode reads
/// that next line through the declared lookahead. Other lines are
/// declarations (`name value` or `name: value`), assignments (`$x = 1`),
/// control flow (`if`, `else`, `return`), at-rules and mixin calls
/// (`+mixin()`, `mixin()`). The state is only whether a `/* */` comment is
/// open.
///
/// The tags follow the CSS mode. A bare name in a value is a constant
/// (`variable+builtin+readonly`), as CSS keywords are: without `$`, a
/// Stylus variable looks the same.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("stylus", initial=Code, lookahead=1, tokenize_line~)
}

///|
/// The Stylus mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `/* */` comment.
  Comment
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
fn indentation(line : StringView) -> Int32 {
  let mut i = 0
  while i < line.length() && is_space(line[i]) {
    i += 1
  }
  i
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let lexer = Lexer::{ line, sink, }
  let mut start = 0
  if state is Comment {
    match line.find("*/") {
      Some(i) => {
        sink.push(0, i + 2, comment)
        start = i + 2
      }
      None => {
        sink.push(indentation(line), line.length(), comment)
        return Comment
      }
    }
  }
  let start = lexer.skip_spaces(start)
  if start == line.length() {
    return Code
  }
  // A deeper-indented next line makes this line a block's head.
  let column = indentation(line)
  let opens_block = sink.next_line(1) is Some(next) &&
    indentation(next) < next.length() &&
    indentation(next) > column
  lexer.statement(start, opens_block)
}

///|
/// A `/* */` comment at `at`. Returns its end, or `None` when it runs past
/// the line.
fn Lexer::block_comment(self : Lexer, at : Int32) -> Int32? {
  match self.line[at + 2:].find("*/") {
    Some(i) => {
      self.sink.push(at, at + 2 + i + 2, comment)
      Some(at + 2 + i + 2)
    }
    None => {
      self.sink.push(at, self.line.length(), comment)
      None
    }
  }
}

///|
/// The end of the line's code: where a `//` comment or a `/*` comment
/// that does not close on this line starts, and whether it is the latter.
/// Quotes and closed `/* */` comments hide the delimiters inside them.
fn Lexer::code_end(self : Lexer, from : Int32) -> (Int32, Bool) {
  let line = self.line
  let n = line.length()
  let mut quote : UInt16 = 0
  let mut i = from
  while i < n {
    let c = line[i]
    if quote != 0 {
      if c == '\\' {
        i += 1
      } else if c == quote {
        quote = 0
      }
    } else if c is ('"' | '\'') {
      quote = c
    } else if c == '/' && i + 1 < n && line[i + 1] == '*' {
      match line[i + 2:].find("*/") {
        Some(offset) => {
          i += 2 + offset + 2
          continue
        }
        None => return (i, true)
      }
    } else if c == '/' &&
      i + 1 < n &&
      line[i + 1] == '/' &&
      (i == 0 || line[i - 1] != ':') {
      return (i, false)
    }
    i += 1
  }
  (n, false)
}

///|
/// The statement starting at `start`. `opens_block` says whether the next
/// line is indented deeper.
fn Lexer::statement(self : Lexer, start : Int32, opens_block : Bool) -> State {
  let line = self.line
  if line[start:] is ['/', '*', ..] {
    guard self.block_comment(start) is Some(end) else { return Comment }
    let next = self.skip_spaces(end)
    if next < line.length() {
      return self.statement(next, opens_block)
    }
    return Code
  }
  let (n, opens_comment) = self.code_end(start)
  self.code(start, n, opens_block)
  self.sink.push(n, line.length(), comment)
  if opens_comment {
    Comment
  } else {
    Code
  }
}

///|
/// The code of a statement over `start..n`, before any `//` comment.
fn Lexer::code(
  self : Lexer,
  start : Int32,
  n : Int32,
  opens_block : Bool,
) -> Unit {
  let line = self.line
  let sink = self.sink
  let trimmed = {
    let mut end = n
    while end > start && is_space(line[end - 1]) {
      end -= 1
    }
    end
  }
  guard trimmed > start else { return }
  let word_end = self.name_end(start)
  let word = line[start:word_end]
  let after = self.skip_spaces(word_end)
  match line[start] {
    '@' => {
      let end = self.name_end(start + 1)
      sink.push(start, end, keyword)
      let next = self.skip_spaces(end)
      match line[start + 1:end] {
        "extend" | "extends" => self.selector(next, n)
        "keyframes" | "-webkit-keyframes" | "-moz-keyframes" => {
          let name = self.name_end(next)
          sink.push(next, name, declaration)
          self.value(name, n)
        }
        _ => self.value(next, n)
      }
      return
    }
    '+' if self.name_end(start + 1) > start + 1 => {
      let end = self.name_end(start + 1)
      sink.push(start, start + 1, keyword)
      sink.push(start + 1, end, function)
      self.value(end, n)
      return
    }
    '$' if self.name_end(start + 1) > start + 1 => {
      let end = self.name_end(start + 1)
      ignore(self.assignment_or_value(start, end, n))
      return
    }
    _ => ()
  }
  if word_end > start {
    if word is ("if" | "unless" | "else" | "for" | "return" | "while") {
      sink.push(start, word_end, keyword)
      self.value(word_end, n)
      return
    }
    // `name = value`, `name ?= value`, `name := value`.
    if self.assignment_or_value(start, word_end, n) {
      return
    }
    // `name(params)` heads a mixin or function definition, or calls one.
    if word_end < n && line[word_end] == '(' {
      let tag = if opens_block { function_declaration } else { function }
      sink.push(start, word_end, tag)
      self.value(word_end, n, params=opens_block)
      return
    }
  }
  let ends_open = line[trimmed - 1] is ('{' | ',')
  if opens_block || ends_open {
    self.selector(start, n)
    return
  }
  if line[start] == '{' {
    // `{$prop} value`: an interpolated property name.
    let end = self.interpolation(start, n)
    self.value(end, n)
    return
  }
  if word_end > start && (after > word_end || (after < n && line[after] == ':')) {
    sink.push(start, word_end, property)
    self.value(word_end, n)
    return
  }
  self.selector(start, n)
}

///|
/// An assignment `name = value` whose name is `start..end`: styles it and
/// returns `true`. Otherwise, when the name starts with `$`, styles the
/// line as a value and returns `true`; else returns `false`.
fn Lexer::assignment_or_value(
  self : Lexer,
  start : Int32,
  end : Int32,
  to : Int32,
) -> Bool {
  let line = self.line
  let op = self.skip_spaces(end)
  let op_end = if op < to && line[op] == '=' && !(line.get(op + 1) is Some('=')) {
    op + 1
  } else if op + 1 < to &&
    line[op] is ('?' | ':' | '+' | '-' | '*' | '/') &&
    line[op + 1] == '=' {
    op + 2
  } else {
    op
  }
  if op_end > op {
    self.sink.push(start, end, declaration)
    self.sink.push(op, op_end, operator)
    self.value(op_end, to)
    return true
  }
  if line[start] == '$' {
    self.value(start, to)
    return true
  }
  false
}

///|
/// `{...}` interpolation at `at`: returns its end.
fn Lexer::interpolation(self : Lexer, at : Int32, to : Int32) -> Int32 {
  self.sink.push(at, at + 1, punctuation)
  let mut close = at + 1
  while close < to && self.line[close] != '}' {
    close += 1
  }
  self.value(at + 1, close)
  if close < to {
    self.sink.push(close, close + 1, punctuation)
    close + 1
  } else {
    close
  }
}

///|
/// A quoted string at `at`. Returns its end.
fn Lexer::string(self : Lexer, at : Int32, to : Int32) -> Int32 {
  let line = self.line
  let quote = line[at]
  let mut i = at + 1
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
    i += 1
  }
  let end = if i > to { to } else { i }
  self.sink.push(at, end, string)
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
      '{' => i = self.interpolation(i, to)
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
        // `&__element` and `&-modifier` extend the parent's class.
        let mut end = i + 1
        while end < to && (is_name(line[end]) || line[end] == '_') {
          end += 1
        }
        sink.push(i + 1, end, meta)
        i = end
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
fn Lexer::value(
  self : Lexer,
  from : Int32,
  to : Int32,
  params~ : Bool = false,
) -> Unit {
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
      '.' if next == '.' => {
        let mut end = i
        while end < to && line[end] == '.' {
          end += 1
        }
        sink.push(i, end, operator)
        i = end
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
        } else if word is ("and" | "or" | "not" | "is" | "isnt" | "defined") {
          sink.push(i, end, operator)
        } else if word is ("if" | "unless" | "else" | "in" | "return" | "for") {
          sink.push(i, end, keyword)
        } else if self.skip_spaces(end) < to &&
          line[self.skip_spaces(end)] == ':' &&
          !(line.get(self.skip_spaces(end) + 1) is Some(':')) {
          // A hash key or a media feature: `{ a: 1 }`, `(max-width: 60px)`.
          sink.push(i, end, property)
        } else if params {
          sink.push(i, end, variable)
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
