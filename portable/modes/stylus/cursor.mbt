///|
priv struct Words {
  mut line : StringView
  mut first : String?
  mut simple : String?
  physical : LineWords
  leading : Int32
}

///|
priv struct LineWords {
  mut first : (Int32, String)?
  mut simple : (Int32, String)?
  mut checked : Int32
  mut present : Bool
  // Each spelling records the scanned prefix and the earliest matching end.
  ends : Map[String, (Int32, Int32?)]
}

///|
fn Conf::words(self : Conf, line : StringView, leading? : Int32) -> Words {
  let physical = match self.recent {
    Some(w) if w.line.start_offset() == line.start_offset() &&
      physical_equal(w.line.data(), line.data()) => {
      if w.line.length() == line.length() {
        w.line = line
        return w
      }
      w.physical
    }
    _ =>
      { first: None, simple: None, checked: 0, present: false, ends: Map([]), }
  }
  let w = {
    line,
    first: None,
    simple: None,
    physical,
    leading: leading.unwrap_or_else(() => {
      @lexer.take_while_view(line, 0, @tokenizer.is_space)
    }),
  }
  self.recent = Some(w)
  w
}

///|
priv struct Stream {
  string : StringView
  words : Words
  start : Int32
  mut pos : Int32
  line_start : Int32
  indent : () -> Int32
  slice : (Int32, Int32) -> String
}

///|
fn index(line : StringView, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
}

///|
fn ascii_char(c : UInt16?) -> String {
  match c {
    Some(u) if u < 128 => u.to_int().to_char().unwrap().to_string()
    Some(_) => "\uFFFD"
    None => ""
  }
}

///|
fn Stream::peek_str(self : Stream) -> String {
  ascii_char(self.string.get(self.pos))
}

///|
fn Stream::peek(self : Stream) -> String? {
  self.string.get(self.pos).map(c => ascii_char(Some(c)))
}

///|
fn Stream::next(self : Stream) -> String? {
  if self.pos >= self.string.length() {
    return None
  }
  let c = self.peek_str()
  self.pos += 1
  Some(c)
}

///|
fn Stream::current(self : Stream) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn Stream::skip_to_end(self : Stream) -> Unit {
  self.pos = self.string.length()
}

///|
fn Stream::eol(self : Stream) -> Bool {
  self.pos >= self.string.length()
}

///|
fn Stream::sol(self : Stream) -> Bool {
  self.pos == self.line_start
}

///|
fn Stream::indentation(self : Stream) -> Int32 {
  (self.indent)()
}

///|
fn Stream::back_up(self : Stream, n : Int32) -> Unit {
  self.pos -= n
}

///|
fn Stream::eat_space(self : Stream) -> Bool {
  let at = self.pos
  if self.string.get(at) is Some(c) && @tokenizer.is_space(c) {
    self.pos = @lexer.take_while_view(self.string, at, @tokenizer.is_space)
  }
  self.pos > at
}

///|
fn Stream::take_while(self : Stream, accepts : (UInt16) -> Bool) -> Unit {
  if self.pos >= 0 {
    self.pos = @lexer.take_while_view(self.string, self.pos, accepts)
  }
}

///|
fn Stream::match_str(self : Stream, word : String) -> Bool {
  let at = index(self.string, self.pos)
  if at <= self.string.length() - word.length() &&
    self.string.range_equal(start=at, word, other_start=0, len=word.length()) {
    self.pos += word.length()
    return true
  }
  false
}

///|
fn test_pattern(pattern : @string.Regex, s : StringView) -> Bool {
  pattern.execute(s) is Some(_)
}

///|
fn Stream::matches(
  self : Stream,
  pattern : Prefix,
  consume~ : Bool = true,
) -> Bool {
  let at = index(self.string, self.pos)
  if self.string.get(at) is Some(c) && c.is_trailing_surrogate() {
    return false
  }
  if pattern.length(self.string[at:]) is Some(n) {
    if consume {
      self.pos += n
    }
    return true
  }
  false
}

///|
let word_operators : Array[String] = [
  "in", "and", "or", "not", "is not", "is a", "is", "isnt", "defined", "if unless",
]

///|
fn Stream::keyword(self : Stream, words : Array[String]) -> Bool {
  let at = index(self.string, self.pos)
  for w in words {
    let n = w.length()
    if n <= self.string.length() - at &&
      self.string.range_equal(start=at, w, other_start=0, len=n) &&
      !(self.string.get(at + n) is Some(c) && @lexer.ascii_word(c)) {
      self.pos += n
      return true
    }
  }
  false
}

///|
fn Stream::hex(self : Stream) -> Bool {
  let at = index(self.string, self.pos)
  let stop = @lexer.take_while_view(self.string, at, c => {
    c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
  })
  let n = stop - at
  if n is (3 | 4 | 6 | 8) &&
    !(self.string.get(stop) is Some(c) && (@lexer.ascii_word(c) || c == '-')) {
    self.pos += n
    return true
  }
  false
}

///|
fn Stream::matches_leading_token(self : Stream) -> Bool {
  let leading = self.words.leading
  if index(self.string, self.start) <= leading {
    return true
  }
  let word = self.current()
  let spaces = @lexer.take_while_view(word, 0, @tokenizer.is_space)
  if spaces == word.length() {
    return self.string[:leading].find(word) is Some(_)
  }
  // The first non-whitespace code unit fixes the only possible match.
  let at = leading - spaces
  at >= 0 &&
  word.length() <= self.string.length() - at &&
  self.string.range_equal(start=at, word, other_start=0, len=word.length())
}

///|
fn first_word(line : StringView, simple~ : Bool, leading? : Int32) -> String {
  let from = leading.unwrap_or_else(() => {
    @lexer.take_while_view(line, 0, @tokenizer.is_space)
  })
  let tail = line[from:]
  if !simple && from == 0 && first_assignment_re.execute(tail) is Some(m) {
    return m.content().to_owned()
  }
  if !simple && assignment_word_re.execute(tail) is Some(m) {
    return m.content().to_owned()
  }
  let re_ = if simple { plain_word_re } else { head_word_re }
  match re_.execute(tail) {
    Some(m) => m.content().to_owned()
    None => ""
  }
}

///|
fn first_word_bound(line : StringView, from : Int32, simple~ : Bool) -> Int32? {
  fn name(c) {
    @lexer.ascii_word(c) || c == '-'
  }
  let end = line.length()
  let name_end = @lexer.take_while_view(line, from, name)
  if simple {
    return if name_end < end { Some(name_end + 1) } else { None }
  }
  // The head pattern accepts one selector prefix, whitespace, a name, and at
  // most three trailing code units (/* followed by an opening paren or comma).
  let prefix = match line.get(from) {
    Some(':') if line.get(from + 1) == Some(':') => 2
    Some(
      '.'
      | '#'
      | '@'
      | '$'
      | '['
      | '0'..<='9'
      | '+'
      | ':'
      | '{'
      | '>'
      | '~'
      | '/'
      | '&',
    ) => 1
    _ => 0
  }
  let head = if prefix == 0 {
    name_end
  } else {
    let after = @lexer.take_while_view(line, from + prefix, @tokenizer.is_space)
    @lexer.take_while_view(line, after, name)
  }
  guard end - head >= 3 else { return None }
  guard name_end > from else { return Some(head + 3) }
  // A name can become a different first word when "= value" comes into view.
  let equal = @lexer.take_while_view(line, name_end, @tokenizer.is_space)
  guard equal < end else { return None }
  let after = if line[equal] == '=' {
    @lexer.take_while_view(line, equal + 1, @tokenizer.is_space)
  } else {
    equal
  }
  if after < end {
    Some((head + 3).max(after + 1))
  } else {
    None
  }
}

///|
fn Words::word(self : Words, simple~ : Bool) -> String {
  let cached = if simple { self.simple } else { self.first }
  if cached is Some(value) {
    return value
  }
  let saved = if simple { self.physical.simple } else { self.physical.first }
  if saved is Some((bound, value)) && self.line.length() >= bound {
    return value
  }
  let value = first_word(self.line, simple~, leading=self.leading)
  if self.line.length() < self.line.data().length() - self.line.start_offset() &&
    first_word_bound(self.line, self.leading, simple~) is Some(bound) {
    if simple {
      self.physical.simple = Some((bound, value))
    } else {
      self.physical.first = Some((bound, value))
    }
  }
  if simple {
    self.simple = Some(value)
  } else {
    self.first = Some(value)
  }
  value
}

///|
fn Stream::line_word(self : Stream) -> String {
  self.words.word(simple=false)
}

///|
fn Stream::simple_word(self : Stream) -> String {
  self.words.word(simple=true)
}

///|
fn lower(s : String) -> String {
  for unit in s.code_units() {
    if unit > 127 || unit is ('A'..<='Z') {
      return @case_mapping.lowercase(s[:])
    }
  }
  s
}

///|
fn Stream::bracket_word(self : Stream, word : String) -> Bool {
  let line = self.string
  let end = line.length()
  let brackets = self.words.physical
  if !brackets.present && end > brackets.checked {
    let tail = line.unsafe_view(start=brackets.checked, end~)
    brackets.present = tail.find_code_unit('[') is Some(_) ||
      tail.find_code_unit(']') is Some(_)
    brackets.checked = end
  }
  guard brackets.present else { return false }
  let checked = match brackets.ends.get(word) {
    Some((_, Some(hit))) => return hit <= end
    Some((checked, None)) if checked >= end => return false
    Some((checked, None)) => checked
    None => 0
  }
  let text = line.data()
  let start = line.start_offset()
  let limit = end.max(checked + checked.min(text.length() - start - checked))
  let hit = bracket_end(text.unsafe_view(start~, end=start + limit), word)
  brackets.ends[word] = (limit, hit)
  hit is Some(at) && at <= end
}

///|
fn bracket_end(line : StringView, word : String) -> Int32? {
  // This branch only runs for a known HTML tag, whose spelling is literal.
  let mut i = 0
  while i < line.length() {
    if line[i] == '[' {
      let at = @lexer.take_while_view(line, i + 1, @tokenizer.is_space)
      if at <= line.length() - word.length() &&
        line.range_equal(start=at, word, other_start=0, len=word.length()) {
        return Some(at + word.length())
      }
    }
    if i <= line.length() - word.length() &&
      line.range_equal(start=i, word, other_start=0, len=word.length()) {
      let close = @lexer.take_while_view(
        line,
        i + word.length(),
        @tokenizer.is_space,
      )
      if line.get(close) == Some(']') {
        return Some(close + 1)
      }
    }
    i += 1
  }
  None
}
