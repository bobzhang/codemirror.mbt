///|
priv struct Cursor {
  line : String
  mut start : Int32
  mut pos : Int32
  quote_end : (UInt16, Int32) -> Int32?
}

///|
fn word(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('$' | '-')
}

///|
fn tag_char(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) && !(c is ('=' | '<' | '>' | '"' | '\'' | '/' | '?'))
}

///|
fn attr_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | ':')
}

///|
fn attr_char(c : UInt16) -> Bool {
  attr_start(c) || c is ('-' | '.' | '0'..<='9')
}

///|
fn index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
priv struct QuoteBoundaries {
  line : String
  hits : Map[UInt16, (Int32, Int32?)]
}

///|
fn QuoteBoundaries::new(line : String) -> QuoteBoundaries {
  { line, hits: Map([]), }
}

///|
fn QuoteBoundaries::next(
  self : QuoteBoundaries,
  quote : UInt16,
  from : Int32,
) -> Int32? {
  match self.hits.get(quote) {
    Some((lo, hit)) if lo <= from && from <= hit.unwrap_or(self.line.length()) =>
      hit
    _ => {
      let hit = next_quote_boundary(self.line, quote, from)
      self.hits[quote] = (from, hit)
      hit
    }
  }
}

///|
fn next_quote_boundary(line : String, quote : UInt16, from : Int32) -> Int32? {
  if quote == '"' {
    return line
      .unsafe_view(start=from, end=line.length())
      .find("\""[:])
      .map(i => from + i)
  }
  // The single-quoted EQName pattern stops at either a double quote or the sequence `':`.
  // Keep the first boundary so later starts can reuse it.
  for i = from; i < line.length(); i = i + 1 {
    if line[i] == '"' || (line[i] == '\'' && line.get(i + 1) == Some(':')) {
      return Some(i)
    }
  }
  None
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  if self.pos >= self.line.length() {
    return None
  }
  let c = self.line.get(self.pos).unwrap_or(0xFFFF)
  self.pos += 1
  Some(c)
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> UInt16? {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
fn Cursor::eat_if(self : Cursor, accept : (UInt16) -> Bool) -> Bool {
  if self.line.get(self.pos) is Some(c) && accept(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::skip(self : Cursor, accept : (UInt16) -> Bool) -> Bool {
  let p = self.pos
  if p >= 0 && p < self.line.length() {
    self.pos = @lexer.take_while(self.line, p, accept)
  }
  self.pos > p
}

///|
fn Cursor::eat_space(self : Cursor) -> Bool {
  self.skip(@tokenizer.is_space)
}

///|
fn Cursor::match_str(
  self : Cursor,
  token : String,
  consume~ : Bool = true,
) -> Bool {
  let a = index(self.line, self.pos)
  let b = index(self.line, self.pos + token.length())
  if b - a == token.length() &&
    self.line.unsafe_range_equal(
      start=a,
      token,
      other_start=0,
      len=token.length(),
    ) {
    if consume {
      self.pos += token.length()
    }
    true
  } else {
    false
  }
}

///|
fn Cursor::current_unit(self : Cursor) -> UInt16? {
  let from = index(self.line, self.start)
  if index(self.line, self.pos) == from + 1 {
    Some(self.line[from])
  } else {
    None
  }
}

///|
let longest_keyword : Int32 = keywords
  .keys()
  .fold(init=0, (n, w) => n.max(w.length()))

///|
fn Cursor::keyword_text(self : Cursor) -> String {
  let from = index(self.line, self.start)
  let end = index(self.line, self.pos)
  if end <= from || end - from > longest_keyword {
    return ""
  }
  @lexer.scalar_slice(self.line, from, end)
}

///|
fn Cursor::paren_ahead(self : Cursor) -> Bool {
  let from = index(self.line, self.pos)
  self.line.get(@lexer.take_while(self.line, from, c => c is (' ' | '\t'))) ==
  Some('(')
}

///|
fn Cursor::number_tail(self : Cursor) -> Unit {
  let from = index(self.line, self.pos)
  let digit = (c : UInt16) => c is ('0'..<='9')
  let mut i = @lexer.take_while(self.line, from, digit)
  if self.line.get(i) == Some('.') {
    i = @lexer.take_while(self.line, i + 1, digit)
  }
  if self.line.get(i) == Some('E') {
    let a = if self.line.get(i + 1) is Some('+' | '-') { i + 2 } else { i + 1 }
    let b = @lexer.take_while(self.line, a, digit)
    if a < b {
      i = b
    }
  }
  self.pos += i - from
}
