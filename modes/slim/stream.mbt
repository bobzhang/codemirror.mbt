///|
priv struct Stream[T] {
  string : String
  mut start : Int32
  mut pos : Int32
  line_start : Int32
  slice : (Int32, Int32) -> String
  token_column : (Int32) -> Int32
  column_at : (Int32) -> Int32
  find_column : (Int32, Int32) -> Int32
  child : (T, Stream[T], Int32?) -> String?
}

///|
fn[T] Stream::sol(self : Stream[T]) -> Bool {
  self.pos == self.line_start
}

///|
fn[T] Stream::eol(self : Stream[T]) -> Bool {
  self.pos >= self.string.length()
}

///|
fn[T] Stream::column(self : Stream[T]) -> Int32 {
  (self.token_column)(self.start)
}

///|
fn[T] Stream::peek(self : Stream[T]) -> String? {
  if self.pos >= self.string.length() {
    None
  } else if self.pos < 0 {
    Some("")
  } else {
    let c = self.string[self.pos]
    Some(
      if c < 128 {
        c.to_int().to_char().unwrap().to_string()
      } else {
        "\uFFFD"
      },
    )
  }
}

///|
fn[T] Stream::next(self : Stream[T]) -> String? {
  let ch = self.peek()
  if ch is Some(_) {
    self.pos += 1
  }
  ch
}

///|
fn[T] Stream::eat(self : Stream[T], ch : String) -> String? {
  if self.peek() == Some(ch) {
    self.next()
  } else {
    None
  }
}

///|
fn[T] Stream::current(self : Stream[T]) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn[T] Stream::back_up(self : Stream[T], n : Int32) -> Unit {
  self.pos -= n
}

///|
fn[T] Stream::skip_to_end(self : Stream[T]) -> Unit {
  self.pos = self.string.length()
}

///|
fn[T] Stream::eat_space(self : Stream[T]) -> Bool {
  let start = self.pos
  if start >= 0 {
    self.pos = @tokenizer.whitespace_end(self.string, start)
  }
  self.pos > start
}

///|
priv enum Rule {
  BackslashEol
  Interp
  Pipe
  CommentPrefix
  Switch
  Doctype
  WrappedAttribute
  Assign
  BoolWord
  TagName
  Angle
  Id
  Class
  Attribute
  Symbol
  CloseHint
  Colon
}

///|
fn ascii_letter(c : UInt16) -> Bool {
  c is ('A'..<='Z' | 'a'..<='z' | '_')
}

///|
fn name_start(c : UInt16) -> Bool {
  ascii_letter(c) ||
  c
  is (0x00C0..<=0x00D6
  | 0x00D8..<=0x00F6
  | 0x00F8..<=0x02FF
  | 0x0370..<=0x037D
  | 0x037F..<=0x1FFF
  | 0x200C..<=0x200D
  | 0x2070..<=0x218F
  | 0x2C00..<=0x2FEF
  | 0x3001..<=0xD7FF
  | 0xF900..<=0xFDCF
  | 0xFDF0..<=0xFFFD)
}

///|
fn name_char(c : UInt16) -> Bool {
  name_start(c) ||
  c is ('-' | '0'..<='9' | 0xB7 | 0x0300..<=0x036F | 0x203F..<=0x2040)
}

///|
fn at(line : String, i : Int32, word : String) -> Bool {
  i >= 0 &&
  i <= line.length() - word.length() &&
  line.unsafe_range_equal(start=i, word, other_start=0, len=word.length())
}

///|
fn kw_end(line : String, i : Int32, word : String) -> Int32? {
  if at(line, i, word) &&
    !(line.get(i + word.length()) is Some(c) && @lexer.ascii_word(c)) {
    Some(i + word.length())
  } else {
    None
  }
}

///|
fn Rule::end(self : Rule, line : String, i : Int32) -> Int32? {
  guard line.get(i) is Some(c) else { return None }
  let n = i + 1
  match self {
    TagName | WrappedAttribute | Attribute => {
      guard c == ':' || name_start(c) else { return None }
      if self is TagName {
        if line.get(n) == Some(':') &&
          line.get(n + 1) is Some(u) &&
          name_char(u) {
          Some(n + 2)
        } else {
          Some(@lexer.take_while(line, n, name_char))
        }
      } else {
        let end = @lexer.take_while(line, n, u => {
          u is (':' | '.') || name_char(u)
        })
        if self is WrappedAttribute ||
          line.get(@tokenizer.whitespace_end(line, end)) == Some('=') {
          Some(end)
        } else {
          None
        }
      }
    }
    Id | Class => {
      guard (self is Id && c == '#') || (self is Class && c == '.') else {
        return None
      }
      let begin = if self is Class && line.get(n) == Some('-') {
        n + 1
      } else {
        n
      }
      guard line.get(begin) is Some(letter) && ascii_letter(letter) else {
        return None
      }
      Some(
        @lexer.take_while(line, begin + 1, u => @lexer.ascii_word(u) || u == '-'),
      )
    }
    BackslashEol => if c == '\\' && n == line.length() { Some(n) } else { None }
    CloseHint => if c == '/' && n == line.length() { Some(n) } else { None }
    Interp =>
      if c == '#' && line.get(n) == Some('{') {
        Some(n + 1)
      } else {
        None
      }
    Pipe => if c is ('|' | '\'') { Some(n) } else { None }
    CommentPrefix => {
      guard c == '/' else { return None }
      if line.get(n) == Some('!') {
        return Some(n + 1)
      }
      if line.get(n) == Some('[') {
        let end = @lexer.take_while(line, n + 1, @lexer.ascii_word)
        if end > n + 1 && line.get(end) == Some(']') {
          return Some(end + 1)
        }
      }
      Some(n)
    }
    Switch | Assign => {
      if self is Switch && c == '-' {
        return Some(n)
      }
      guard c == '=' else { return None }
      let end = if line.get(n) == Some('=') { n + 1 } else { n }
      Some(
        if self is Switch && line.get(end) is Some('<' | '>') {
          end + 1
        } else {
          end
        },
      )
    }
    Doctype => kw_end(line, i, "doctype")
    BoolWord =>
      match c {
        't' => kw_end(line, i, "true")
        'f' => kw_end(line, i, "false")
        'n' => kw_end(line, i, "nil")
        _ => None
      }
    Angle =>
      match c {
        '<' => Some(if line.get(n) == Some('>') { n + 1 } else { n })
        '>' => Some(if line.get(n) == Some('<') { n + 1 } else { n })
        _ => None
      }
    Symbol =>
      if !@tokenizer.is_space(c) && at(line, n, ",:") {
        Some(n + 1)
      } else {
        None
      }
    Colon => if c == ':' { Some(n) } else { None }
  }
}

///|
fn[T] Stream::offset(self : Stream[T]) -> Int32 {
  if self.pos < 0 {
    (self.string.length() + self.pos).max(0)
  } else {
    self.pos.min(self.string.length())
  }
}

///|
fn[T] Stream::matches(
  self : Stream[T],
  r : Rule,
  consume~ : Bool = true,
) -> Bool {
  let from = self.offset()
  guard r.end(self.string, from) is Some(end) else { return false }
  if consume {
    self.pos += end - from
  }
  true
}

///|
fn[T] Stream::open_bracket(self : Stream[T]) -> String? {
  let i = self.offset()
  guard self.string.get(i) is Some(c) && c is ('[' | '{' | '(') else {
    return None
  }
  self.pos += 1
  Some(c.to_int().to_char().unwrap().to_string())
}

///|
fn[T] Stream::filter_name(self : Stream[T]) -> String? {
  let from = self.offset()
  for (name, _) in embedded {
    let end = from + name.length()
    if at(self.string, from, name) && self.string.get(end) == Some(':') {
      self.pos += name.length() + 1
      return Some(name)
    }
  }
  None
}

///|
fn odd_trailing_backslash(line : String) -> Bool {
  let mut i = line.length()
  while i > 0 && line[i - 1] == '\\' {
    i -= 1
  }
  (line.length() - i) % 2 == 1
}
