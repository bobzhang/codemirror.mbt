///|
/// TOML as a `Mode[State]`.
///
/// A line is a `[table]` or `[[array]]` header, a `key = value` pair, or a
/// continuation of a value that spans lines: a multi-line string or an
/// array. Inside arrays and inline tables, keys and values alternate as the
/// enclosing brackets say, so the state records the open brackets: their
/// depth and, one bit each, whether each is an inline table. Past 62 levels
/// the deeper brackets count as arrays.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "toml",
    initial={ string: NoString, depth: 0, tables: 0, },
    tokenize_line~,
  )
}

///|
/// The TOML mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// A multi-line string left open.
  string : Multiline
  /// How many arrays and inline tables are open.
  depth : Int32
  /// Bit `i` is set when the bracket at depth `i + 1` is an inline table.
  tables : Int64
}

///|
#derive(Eq, Hash, Debug)
priv enum Multiline {
  NoString
  /// `"""`, with escapes.
  Basic
  /// `'''`, without.
  Literal
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn is_bare(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-')
}

///|
/// The mutable cursor over one line.
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  mut pos : Int32
  mut depth : Int32
  mut tables : Int64
}

///|
fn Line::skip_spaces(self : Line) -> Unit {
  while self.pos < self.text.length() && is_space(self.text[self.pos]) {
    self.pos += 1
  }
}

///|
fn Line::at_end(self : Line) -> Bool {
  self.pos >= self.text.length()
}

///|
fn Line::peek(self : Line) -> UInt16 {
  self.text[self.pos]
}

///|
/// Whether the innermost open bracket is an inline table.
fn Line::in_table(self : Line) -> Bool {
  self.depth > 0 &&
  self.depth <= 62 &&
  (self.tables & (1L << (self.depth - 1))) != 0
}

///|
fn Line::open(self : Line, table : Bool) -> Unit {
  self.sink.push(self.pos, self.pos + 1, punctuation)
  self.pos += 1
  self.depth += 1
  if self.depth <= 62 {
    let bit = 1L << (self.depth - 1)
    self.tables = if table {
      self.tables | bit
    } else {
      self.tables & bit.lnot()
    }
  }
}

///|
fn Line::close(self : Line) -> Unit {
  self.sink.push(self.pos, self.pos + 1, punctuation)
  self.pos += 1
  if self.depth > 0 {
    // Forget the closed bracket's kind, so equal depths mean equal states.
    if self.depth <= 62 {
      self.tables = self.tables & (1L << (self.depth - 1)).lnot()
    }
    self.depth -= 1
  }
}

///|
fn tokenize_line(
  text : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let line = Line::{
    text,
    sink,
    pos: 0,
    depth: state.depth,
    tables: state.tables,
  }
  // Outside brackets, a line starts with a key or a header; inside an
  // array it continues with values, inside an inline table with keys.
  let mut key = line.depth == 0 || line.in_table()
  match state.string {
    NoString => {
      line.skip_spaces()
      if line.depth == 0 && !line.at_end() && line.peek() == '[' {
        return line.header()
      }
    }
    kind => {
      guard line.multiline(kind, 0) else { return state }
      key = false
    }
  }
  line.items(key)
}

///|
/// `[table]` or `[[array.of.tables]]`, then an optional comment.
fn Line::header(self : Line) -> State {
  let text = self.text
  let start = self.pos
  let double = start + 1 < text.length() && text[start + 1] == '['
  let open = if double { 2 } else { 1 }
  self.sink.push(start, start + open, punctuation)
  self.pos = start + open
  while !self.at_end() && self.peek() != ']' && self.peek() != '#' {
    match self.peek() {
      '"' | '\'' => self.single_line_string(heading)
      c if is_space(c) => self.pos += 1
      _ => {
        self.sink.push(self.pos, self.pos + 1, heading)
        self.pos += 1
      }
    }
  }
  if !self.at_end() && self.peek() == ']' {
    let close = if double &&
      self.pos + 1 < text.length() &&
      text[self.pos + 1] == ']' {
      2
    } else {
      1
    }
    self.sink.push(self.pos, self.pos + close, punctuation)
    self.pos += close
  }
  self.rest()
  self.state(NoString)
}

///|
fn Line::state(self : Line, string : Multiline) -> State {
  { string, depth: self.depth, tables: self.tables, }
}

///|
/// What may follow a complete line: spaces and a comment. Anything else is
/// left plain.
fn Line::rest(self : Line) -> Unit {
  self.skip_spaces()
  if !self.at_end() && self.peek() == '#' {
    self.sink.push(self.pos, self.text.length(), comment)
    self.pos = self.text.length()
  }
}

///|
/// Keys and values to the end of the line, starting at a key when `key`.
/// Returns the state for the next line.
fn Line::items(self : Line, key : Bool) -> State {
  let mut key = key
  while true {
    self.skip_spaces()
    guard !self.at_end() else { break }
    let c = self.peek()
    match c {
      '#' => {
        self.sink.push(self.pos, self.text.length(), comment)
        break
      }
      '=' => {
        self.sink.push(self.pos, self.pos + 1, operator)
        self.pos += 1
        key = false
      }
      '.' if key => {
        self.sink.push(self.pos, self.pos + 1, punctuation)
        self.pos += 1
      }
      ',' => {
        self.sink.push(self.pos, self.pos + 1, punctuation)
        self.pos += 1
        key = self.in_table()
      }
      '[' if !key => self.open(false)
      '{' if !key => {
        self.open(true)
        key = true
      }
      ']' | '}' => {
        self.close()
        key = false
      }
      '"' | '\'' if key => self.single_line_string(property)
      '"' | '\'' => {
        let triple = self.pos + 2 < self.text.length() &&
          self.text[self.pos + 1] == c &&
          self.text[self.pos + 2] == c
        if triple {
          let kind = if c == '"' { Basic } else { Literal }
          self.sink.push(self.pos, self.pos + 3, string)
          guard self.multiline(kind, self.pos + 3) else {
            return self.state(kind)
          }
        } else {
          self.single_line_string(string)
        }
      }
      _ if key => {
        let start = self.pos
        while !self.at_end() && is_bare(self.peek()) {
          self.pos += 1
        }
        if self.pos == start {
          self.sink.push(start, start + 1, invalid)
          self.pos += 1
        } else {
          self.sink.push(start, self.pos, property)
        }
      }
      _ => self.scalar()
    }
  }
  self.state(NoString)
}

///|
/// A one-line string from the quote at `pos`, tagged `tag`, with escapes
/// in basic strings.
fn Line::single_line_string(self : Line, tag : @syntax.Tag) -> Unit {
  let text = self.text
  let quote = text[self.pos]
  let start = self.pos
  let mut run = start
  self.pos += 1
  while !self.at_end() {
    let c = self.peek()
    if c == quote {
      self.pos += 1
      break
    }
    if c == '\\' && quote == '"' {
      self.sink.push(run, self.pos, tag)
      let end = escape_end(text, self.pos)
      self.sink.push(self.pos, end, escape)
      self.pos = end
      run = end
      continue
    }
    self.pos += 1
  }
  self.sink.push(run, self.pos, tag)
}

///|
/// The end of the escape sequence at `at`, which holds a backslash.
fn escape_end(text : StringView, at : Int32) -> Int32 {
  let n = text.length()
  guard at + 1 < n else { return n }
  let digits = match text[at + 1] {
    'u' => 4
    'U' => 8
    'x' => 2
    _ => return at + 2
  }
  let mut end = at + 2
  while end < n &&
        end < at + 2 + digits &&
        text[end] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
    end += 1
  }
  end
}

///|
/// The body of a multi-line string from `from` to its closing delimiter or
/// the end of the line. Returns whether it closed; `pos` is then past it.
fn Line::multiline(self : Line, kind : Multiline, from : Int32) -> Bool {
  let text = self.text
  let n = text.length()
  let quote : UInt16 = if kind is Basic { '"' } else { '\'' }
  let mut i = from
  let mut run = from
  while i < n {
    let c = text[i]
    if c == quote && i + 2 < n && text[i + 1] == quote && text[i + 2] == quote {
      // Up to two more quotes just before the delimiter belong to the string.
      let mut end = i + 3
      while end < n && end < i + 5 && text[end] == quote {
        end += 1
      }
      self.sink.push(run, end, string)
      self.pos = end
      return true
    }
    if c == '\\' && kind is Basic {
      self.sink.push(run, i, string)
      // A backslash at the end of a line trims the line break.
      let end = escape_end(text, i)
      self.sink.push(i, end, escape)
      i = end
      run = end
      continue
    }
    i += 1
  }
  self.sink.push(run, n, string)
  self.pos = n
  false
}

///|
/// A bare value: a boolean, a number, a date or time, or a mistake.
fn Line::scalar(self : Line) -> Unit {
  let text = self.text
  let start = self.pos
  let mut end = start
  // Dates may hold one space between the date and the time.
  while end < text.length() {
    let c = text[end]
    if c is (',' | ']' | '}' | '#' | '=') {
      break
    }
    if is_space(c) {
      let date_time = end + 1 < text.length() &&
        text[end + 1] is ('0'..<='9') &&
        end - start == 10 &&
        text[start + 4] == '-'
      guard date_time else { break }
    }
    end += 1
  }
  if end == start {
    end = start + 1
  }
  let word = text[start:end]
  let tag = match word {
    "true" | "false" => keyword
    _ => if is_number(word) { number } else { invalid }
  }
  self.sink.push(start, end, tag)
  self.pos = end
}

///|
/// Integers, floats, `inf` and `nan`, dates and times.
fn is_number(word : StringView) -> Bool {
  lexmatch word with longest {
    re"^[+\-]?(?:0|[1-9](?:_?[0-9])*)(?:\.[0-9](?:_?[0-9])*)?(?:[eE][+\-]?[0-9](?:_?[0-9])*)?$" =>
      true
    re"^0x[0-9a-fA-F](?:_?[0-9a-fA-F])*$" => true
    re"^0o[0-7](?:_?[0-7])*$" => true
    re"^0b[01](?:_?[01])*$" => true
    re"^[+\-]?(?:inf|nan)$" => true
    re"^[0-9]{4}-[0-9]{2}-[0-9]{2}(?:[Tt ][0-9]{2}:[0-9]{2}(?::[0-9]{2}(?:\.[0-9]+)?)?(?:[Zz]|[+\-][0-9]{2}:[0-9]{2})?)?$" =>
      true
    re"^[0-9]{2}:[0-9]{2}(?::[0-9]{2}(?:\.[0-9]+)?)?$" => true
    _ => false
  }
}
