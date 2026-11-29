///|
priv struct Cursor[T] {
  string : String
  mut pos : Int32
  mut start : Int32
  visual_column : (Int32) -> Int32
  line_text : () -> String
  next_line : () -> String?
  delegate : (T, Int32, Int32) -> (Int32, Int32, String?)
}

///|
fn[T] Cursor::column(self : Cursor[T]) -> Int32 {
  (self.visual_column)(self.start)
}

///|
fn[T] Cursor::read_child(self : Cursor[T], child : T) -> String? {
  let (start, end, style) = (self.delegate)(child, self.start, self.pos)
  self.start = start
  self.pos = end
  style
}

///|
fn slice_index(text : String, offset : Int32) -> Int32 {
  if offset < 0 {
    (text.length() + offset).max(0)
  } else {
    offset.min(text.length())
  }
}

///|
fn[T] Cursor::char_at(self : Cursor[T], i : Int32) -> String {
  if i < 0 || i >= self.string.length() {
    ""
  } else {
    self.string.unsafe_view(start=i, end=i + 1).to_owned()
  }
}

///|
fn[T] Cursor::peek(self : Cursor[T]) -> String? {
  if self.pos >= self.string.length() {
    None
  } else {
    Some(self.char_at(self.pos))
  }
}

///|
fn[T] Cursor::next(self : Cursor[T]) -> String? {
  let c = self.peek()
  if c is Some(_) {
    self.pos += 1
  }
  c
}

///|
fn[T] Cursor::eat(self : Cursor[T], ch : String) -> String? {
  if self.peek() == Some(ch) {
    self.pos += 1
    Some(ch)
  } else {
    None
  }
}

///|
fn[T] Cursor::eat_while(self : Cursor[T], ch : String) -> Bool {
  let start = self.pos
  while self.eat(ch) is Some(_) {
    ()
  }
  self.pos != start
}

///|
fn[T] Cursor::eat_space(self : Cursor[T]) -> Bool {
  let from = self.pos
  if from >= 0 {
    self.pos = @tokenizer.whitespace_end(self.string, from)
  }
  self.pos != from
}

///|
fn[T] Cursor::current(self : Cursor[T]) -> String {
  let end = slice_index(self.string, self.pos)
  self.string
  .unsafe_view(start=slice_index(self.string, self.start).min(end), end~)
  .to_owned()
}

///|
fn[T] Cursor::skip_to_end(self : Cursor[T]) -> Unit {
  self.pos = self.string.length()
}

///|
fn[T] Cursor::back_up(self : Cursor[T], n : Int32) -> Unit {
  self.pos -= n
}

///|
fn[T] Cursor::find_gt(self : Cursor[T]) -> Int32 {
  let from = self.pos.max(0).min(self.string.length())
  self.string
  .unsafe_view(start=from, end=self.string.length())
  .find_code_unit('>')
  .map(i => from + i)
  .unwrap_or(-1)
}

///|
fn[T] Cursor::match_str(self : Cursor[T], text : String) -> Bool {
  let from = slice_index(self.string, self.pos)
  let end = slice_index(self.string, self.pos + text.length())
  if end - from == text.length() &&
    self.string.unsafe_view(start=from, end~).has_prefix(text) {
    self.pos += text.length()
    true
  } else {
    false
  }
}

///|
fn[T] Cursor::match_re(
  self : Cursor[T],
  re_ : @string.Regex,
  consume~ : Bool = true,
) -> @string.MatchResult? {
  let from = slice_index(self.string, self.pos)
  let result = re_.execute(
    self.string.unsafe_view(start=from, end=self.string.length()),
  )
  if result is Some(m) && m.before().is_empty() {
    if consume {
      self.pos += m.content().length()
    }
    result
  } else {
    None
  }
}

///|
fn[T] Cursor::matches(
  self : Cursor[T],
  re_ : @string.Regex,
  consume~ : Bool = true,
) -> Bool {
  self.match_re(re_, consume~) is Some(_)
}

///|
fn[T] Cursor::eat_text(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  let end = @lexer.take_while(self.string, from, c => {
    !(c
    is ('#'
    | '!'
    | '['
    | ']'
    | '*'
    | '_'
    | '\\'
    | '<'
    | '>'
    | '`'
    | ' '
    | '\u0022'
    | '\''
    | '('
    | '~'
    | ':'))
  })
  self.pos += end - from
  end != from
}

///|
fn[T] Cursor::horizontal_rule(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  let line = self.string
  guard line.get(from) is Some(marker) && marker is ('*' | '-' | '_') else {
    return false
  }
  let mut n = 0
  for i = from; i < line.length(); {
    guard line[i] == marker else { return false }
    n += 1
    continue @tokenizer.whitespace_end(line, i + 1)
  }
  if n < 3 {
    return false
  }
  self.pos += line.length() - from
  true
}

///|
fn[T] Cursor::task(self : Cursor[T], consume : Bool) -> Bool? {
  let i = slice_index(self.string, self.pos)
  let line = self.string
  guard line.get(i) == Some('[') &&
    line.get(i + 1) is Some(c) &&
    c is (' ' | 'X' | 'x') &&
    line.get(i + 2) == Some(']') &&
    line.get(i + 3) is Some(ws) &&
    @tokenizer.is_space(ws) else {
    return None
  }
  if consume {
    self.pos += 3
  }
  Some(c == ' ')
}

///|
fn is_fence_end(line : String, from : Int32, opening : String) -> Bool {
  let marker = opening[0]
  let end = @lexer.take_while(line, from, c => c == marker)
  end - from >= opening.length() &&
  @lexer.take_while(line, end, c => c == ' ') == line.length()
}

///|
fn[T] Cursor::fence_end(self : Cursor[T], opening : String) -> Bool {
  let from = slice_index(self.string, self.pos)
  guard is_fence_end(self.string, from, opening) else { return false }
  self.pos += self.string.length() - from
  true
}

///|
fn is_space(ch : String) -> Bool {
  ch.get(0) is Some(c) && @tokenizer.is_space(c)
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
}

///|
fn[T] Cursor::continued_title(self : Cursor[T], closing : String) -> Bool {
  guard closing.get(0) is Some(marker) else { return false }
  let line = self.string
  let from = slice_index(line, self.pos)
  let first = @tokenizer.whitespace_end(line, from)
  let end = if line.get(first) == Some('\\') &&
    line.get(first + 1) is Some(c) &&
    dot(c) {
    first + 2
  } else {
    @lexer.take_while(line, first, c => c != marker && c != '\\')
  }
  if end > first && line.get(end) == Some(marker) {
    self.pos += end + 1 - from
    return true
  }
  // The leading whitespace is greedy but may give back a unit for the
  // required title body, including when the delimiter is itself whitespace.
  for i = first; i > from; i = i - 1 {
    if line.get(i) == Some(marker) && line[i - 1] != marker {
      self.pos += i + 1 - from
      return true
    }
  }
  false
}

///|
fn[T] Cursor::link_body(self : Cursor[T], closing : String) -> Unit {
  let close = closing[0]
  let open : UInt16 = if close == ')' { '(' } else { '[' }
  let line = self.string
  let from = slice_index(line, self.pos)
  let mut nested = false
  for i = from; i < line.length(); {
    let c = line[i]
    if c == '\\' {
      guard line.get(i + 1) is Some(next) && dot(next) else { return }
      continue i + 2
    }
    if c == open {
      if nested {
        return
      }
      nested = true
    } else if c == close {
      if !nested {
        self.pos += i - from
        return
      }
      nested = false
    }
    continue i + 1
  }
}

///|
fn indentation_width(text : StringView) -> Int32 {
  let mut width = text.length()
  for i in 0..<text.length() {
    if text[i] == '\t' {
      width += 3
    }
  }
  width
}
