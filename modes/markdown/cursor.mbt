///|
priv struct Cursor[T] {
  string : String
  line_start : Int32
  mut pos : Int32
  mut start : Int32
  visual_column : (Int32) -> Int32
  lookahead : () -> Lookahead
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
  let result = re_.execute((self.lookahead)().regex_input(from))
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
fn is_space(ch : String) -> Bool {
  ch.get(0) is Some(c) && @tokenizer.is_space(c)
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
}

///|
fn link_definition(line : String) -> Bool {
  let open = @tokenizer.whitespace_end(line, 0)
  guard line.get(open) == Some('[') else { return false }
  let from = open + 1
  guard line.unsafe_view(start=from, end=line.length()).find_code_unit(']')
    is Some(n) &&
    n > 0 else {
    return false
  }
  let colon = from + n + 1
  line.get(colon) == Some(':') &&
  @lexer.take_while(line, colon + 1, dot) == line.length()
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
  let line = self.string
  let from = slice_index(line, self.pos)
  let close = closing[0]
  let open : UInt16 = if close == ')' { '(' } else { '[' }
  let ahead = (self.lookahead)()
  let cached = if close == ')' { ahead.parens } else { ahead.brackets }
  if cached is Some((origin, hits)) && from >= origin {
    if hits[from - origin] >= 0 {
      self.pos += hits[from - origin] - from
    }
    return
  }
  let mut nested = false
  let mut i = from
  while i < line.length() {
    let c = line[i]
    if c == '\\' {
      guard line.get(i + 1) is Some(next) && dot(next) else { break }
      i += 2
      continue
    }
    if c == open {
      if nested {
        break
      }
      nested = true
    } else if c == close {
      if !nested {
        self.pos += i - from
        return
      }
      nested = false
    }
    i += 1
  }
  // Ordinary successful links scan only the text they consume. A long failed
  // match, however, leaves the next raw callback just one unit further along.
  if i - from >= 32 {
    let origin = match cached {
      Some((_, old)) => (from - old.length()).max(0)
      None => from
    }
    let hits = (origin, link_closers(line, origin, open, close))
    if close == ')' {
      ahead.parens = Some(hits)
    } else {
      ahead.brackets = Some(hits)
    }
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

///|
priv struct Lookahead {
  line : String
  mut regex_text : (Int32, StringView)?
  mut fence : FenceIndent?
  mut first_trailing_space : Int32?
  mut parens : (Int32, FixedArray[Int32])?
  mut brackets : (Int32, FixedArray[Int32])?
}

///|
fn Lookahead::new(line : String) -> Lookahead {
  {
    line,
    regex_text: None,
    fence: None,
    first_trailing_space: None,
    parens: None,
    brackets: None,
  }
}

///|
// Markdown's regular expressions distinguish ASCII syntax and whitespace.
// Their other character classes match one UTF-16 unit in CodeMirror. Map
// surrogate units to equally wide ordinary characters for those matches,
// including a half exposed when a raw host truncates its physical line.
fn Lookahead::regex_input(self : Lookahead, from : Int32) -> StringView {
  let text = self.line
  let origin = match self.regex_text {
    Some((origin, view)) if from >= origin =>
      return view.unsafe_view(start=from - origin, end=view.length())
    // Grow geometrically on rewinds. A one-unit HTML lookbehind can stay
    // inside its current island, even when the physical prefix is very long.
    Some((_, view)) => (from - view.length().max(1)).max(0)
    None => from // A host may expose a new, longer prefix after every island.
  }
  let mut start = origin
  let mut output : StringBuilder? = None
  for i in origin..<text.length() {
    if text[i] is (0xD800..<=0xDFFF) {
      let b = match output {
        Some(b) => b
        None => {
          let b = StringBuilder()
          output = Some(b)
          b
        }
      }
      b.write_view(text.unsafe_view(start~, end=i))
      b.write_char('\uFFFD')
      start = i + 1
    }
  }
  let result = match output {
    None => text.unsafe_view(start=origin, end=text.length())
    Some(b) => {
      b.write_view(text.unsafe_view(start~, end=text.length()))
      b.to_string()[:]
    }
  }
  self.regex_text = Some((origin, result))
  result.unsafe_view(start=from - origin, end=result.length())
}

///|
fn[T] Cursor::remaining_spaces(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  guard self.string.get(from) == Some(' ') else { return false }
  let ahead = (self.lookahead)()
  let first = match ahead.first_trailing_space {
    Some(first) => first
    None => {
      let mut first = self.string.length()
      while first > 0 && self.string[first - 1] == ' ' {
        first -= 1
      }
      ahead.first_trailing_space = Some(first)
      first
    }
  }
  from >= first
}

///|
/// For each possible start, find the next closer under Markdown's one-level
/// nesting rule. 'nested' is the outcome starting inside a matched opener:
/// a second opener fails, while a closer returns to the outer state.
fn link_closers(
  line : String,
  from : Int32,
  open : UInt16,
  close : UInt16,
) -> FixedArray[Int32] {
  let hits = FixedArray::make(line.length() - from + 2, -1)
  let mut nested = -1
  let mut nested_after_next = -1
  for j = line.length() - from - 1; j >= 0; j = j - 1 {
    let i = from + j
    let old_nested = nested
    let c = line[i]
    if c == close {
      hits[j] = i
      nested = hits[j + 1]
    } else if c == open {
      hits[j] = nested
      nested = -1
    } else if c == '\\' {
      if line.get(i + 1) is Some(next) && dot(next) {
        hits[j] = hits[j + 2]
        nested = nested_after_next
      } else {
        nested = -1
      }
    } else {
      hits[j] = hits[j + 1]
    }
    nested_after_next = old_nested
  }
  hits
}

///|
priv struct FenceIndent {
  opening : String
  origin : Int32
  from : Int32
  end : Int32
  width : Int32?
}

///|
// The suffix decides whether there is a candidate. Only then inspect its
// prefix. A custom fence mode may consume indentation one unit at a time,
// so every position in the same immutable whitespace run shares the result.
fn Lookahead::fence_indent(
  self : Lookahead,
  opening : String,
  origin : Int32,
  from : Int32,
) -> (Int32, Int32?) {
  if self.fence is Some(saved) &&
    saved.origin == origin &&
    saved.opening == opening &&
    saved.from <= from &&
    from <= saved.end {
    return (saved.end, saved.width)
  }
  let line = self.line
  let end = @lexer.take_while(line, from, c => c is (' ' | '\t'))
  let width = if end >= origin && is_fence_end(line, end, opening) {
    let mut columns = 0
    for i = end - 1; i >= from.min(origin); i = i - 1 {
      let step = match line[i] {
        ' ' => 1
        '\t' => 4
        _ => break None
      }
      if i >= origin {
        columns += step
      }
    } nobreak {
      Some(columns)
    }
  } else {
    None
  }
  // Every later start in this whitespace run reaches the same candidate,
  // including starts before a hidden origin. A nonspace ends the interval.
  if from < end {
    self.fence = Some({ opening, origin, from, end, width, })
  }
  (end, width)
}
