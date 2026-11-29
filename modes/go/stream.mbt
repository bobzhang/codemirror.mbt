// Line cursor for the standalone tokenizer. The JS build uses CodeMirror's
// StringStream directly so nested modes retain its line-start and column state.

///|
priv struct StringStream {
  string : String
  mut start : Int32
  mut pos : Int32
  tab_size : Int32
  mut column_pos : Int32
  mut column_value : Int32
}

///|
fn StringStream::new(string : String, tab_size~ : Int32) -> StringStream {
  {
    string,
    start: 0,
    pos: 0,
    tab_size: if tab_size == 0 {
      8
    } else {
      tab_size
    },
    column_pos: 0,
    column_value: 0,
  }
}

///|
fn StringStream::eol(self : StringStream) -> Bool {
  self.pos >= self.string.length()
}

///|
fn StringStream::sol(self : StringStream) -> Bool {
  self.pos == 0
}

///|
fn StringStream::current(self : StringStream) -> String {
  self.string.clamped_view(start=self.start, end=self.pos).to_owned()
}

///|
/// ECMAScript WhiteSpace and LineTerminator, as matched by StringStream.eatSpace.
fn is_space(c : UInt16) -> Bool {
  match c {
    0x0009..<=0x000D
    | 0x0020
    | 0x00A0
    | 0x1680
    | 0x2000..<=0x200A
    | 0x2028
    | 0x2029
    | 0x202F
    | 0x205F
    | 0x3000
    | 0xFEFF => true
    _ => false
  }
}

///|
fn StringStream::eat_space(self : StringStream) -> Bool {
  let before = self.pos
  while !self.eol() && is_space(self.string[self.pos]) {
    self.pos += 1
  }
  self.pos > before
}

///|
fn advance_column(col : Int32, c : UInt16, tab_size : Int32) -> Int32 {
  if c == '\t' {
    col + tab_size - col % tab_size
  } else {
    col + 1
  }
}

///|
fn StringStream::column(self : StringStream) -> Int32 {
  for i in self.column_pos..<self.start {
    self.column_value = advance_column(
      self.column_value,
      self.string[i],
      self.tab_size,
    )
  }
  self.column_pos = self.start
  self.column_value
}

///|
fn StringStream::indentation(self : StringStream) -> Int32 {
  let mut col = 0
  for i in 0..<self.string.length() {
    let c = self.string[i]
    guard is_space(c) else { break }
    col = advance_column(col, c, self.tab_size)
  }
  col
}
