///|
priv struct Words {
  line : String
  mut first : String?
  mut simple : String?
  // Unchecked, bracket-free, or a table keyed by the exact tag spelling.
  mut bracket_matches : Map[String, Bool]??
  leading : Int32
}

///|
fn Conf::words(self : Conf, line : String) -> Words {
  if self.recent is Some(w) && physical_equal(w.line, line) {
    return w
  }
  let w = {
    line,
    first: None,
    simple: None,
    bracket_matches: None,
    leading: @tokenizer.whitespace_end(line, 0),
  }
  self.recent = Some(w)
  w
}

///|
priv struct Stream {
  string : String
  words : Words
  start : Int32
  mut pos : Int32
  line_start : Int32
  indent : () -> Int32
  slice : (Int32, Int32) -> String
}

///|
fn index(line : String, i : Int32) -> Int32 {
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
    self.pos = @tokenizer.whitespace_end(self.string, at)
  }
  self.pos > at
}

///|
fn Stream::take_while(self : Stream, accepts : (UInt16) -> Bool) -> Unit {
  if self.pos >= 0 {
    self.pos = @lexer.take_while(self.string, self.pos, accepts)
  }
}

///|
fn Stream::match_str(self : Stream, word : String) -> Bool {
  let at = index(self.string, self.pos)
  if at <= self.string.length() - word.length() &&
    self.string.unsafe_range_equal(
      start=at,
      word,
      other_start=0,
      len=word.length(),
    ) {
    self.pos += word.length()
    return true
  }
  false
}

///|
fn test_pattern(pattern : @string.Regex, s : String) -> Bool {
  pattern.execute(s[:]) is Some(_)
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
      self.string.unsafe_range_equal(start=at, w, other_start=0, len=n) &&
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
  let stop = @lexer.take_while(self.string, at, c => {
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
  let spaces = @tokenizer.whitespace_end(word, 0)
  if spaces == word.length() {
    return self.string[:leading].find(word) is Some(_)
  }
  // The first non-whitespace code unit fixes the only possible match.
  let at = leading - spaces
  at >= 0 &&
  word.length() <= self.string.length() - at &&
  self.string.unsafe_range_equal(
    start=at,
    word,
    other_start=0,
    len=word.length(),
  )
}

///|
fn first_word(line : String, simple~ : Bool) -> String {
  let from = @tokenizer.whitespace_end(line, 0)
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
fn Stream::line_word(self : Stream) -> String {
  if self.words.first is Some(w) {
    return w
  }
  let w = first_word(self.string, simple=false)
  self.words.first = Some(w)
  w
}

///|
fn Stream::simple_word(self : Stream) -> String {
  if self.words.simple is Some(w) {
    return w
  }
  let w = first_word(self.string, simple=true)
  self.words.simple = Some(w)
  w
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
  let matches = match self.words.bracket_matches {
    Some(m) => m
    None => {
      let m = if line[:].find_code_unit('[') is Some(_) ||
        line[:].find_code_unit(']') is Some(_) {
        Some(Map([]))
      } else {
        None
      }
      self.words.bracket_matches = Some(m)
      m
    }
  }
  guard matches is Some(cache) else { return false }
  if cache.get(word) is Some(answer) {
    return answer
  }
  let found = bracket_contains(line, word)
  cache[word] = found
  found
}

///|
fn bracket_contains(line : String, word : String) -> Bool {
  // This branch only runs for a known HTML tag, whose spelling is literal.
  let mut i = 0
  while i < line.length() {
    if line[i] == '[' {
      let at = @tokenizer.whitespace_end(line, i + 1)
      if at <= line.length() - word.length() &&
        line.unsafe_range_equal(
          start=at,
          word,
          other_start=0,
          len=word.length(),
        ) {
        return true
      }
    }
    if i <= line.length() - word.length() &&
      line.unsafe_range_equal(start=i, word, other_start=0, len=word.length()) &&
      line.get(@tokenizer.whitespace_end(line, i + word.length())) == Some(']') {
      return true
    }
    i += 1
  }
  false
}
