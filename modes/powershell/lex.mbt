///|
priv struct Cursor {
  line : String
  origin : Int32
  mut pos : Int32
}

///|
fn Cursor::peek(self : Cursor) -> UInt16? {
  if self.pos < 0 {
    Some(0)
  } else {
    self.line.get(self.pos)
  }
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  let c = self.peek()
  if c is Some(_) {
    self.pos += 1
  }
  c
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn slice_from(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn Cursor::match_pair(self : Cursor, a : UInt16, b : UInt16) -> Bool {
  let i = slice_from(self.line, self.pos)
  if slice_from(self.line, self.pos + 2) - i == 2 &&
    self.line.get(i) == Some(a) &&
    self.line.get(i + 1) == Some(b) {
    self.pos += 2
    true
  } else {
    false
  }
}

///|
fn name_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn var_char(c : UInt16) -> Bool {
  name_char(c) || c == ':'
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn hex(c : UInt16) -> Bool {
  digit(c) || c is ('a'..<='f' | 'A'..<='F')
}

///|
fn number_end(line : String, pos : Int32) -> Int32? {
  let mut i = pos
  if line[i] == '0' &&
    line.get(i + 1) is Some('x' | 'X') &&
    line.get(i + 2) is Some(c) &&
    hex(c) {
    i = @lexer.take_while(line, i + 3, hex)
  } else {
    let digits = @lexer.take_while(line, pos, digit)
    if line.get(digits) == Some('.') &&
      line.get(digits + 1) is Some(c) &&
      digit(c) {
      i = @lexer.take_while(line, digits + 2, digit)
    } else if digits == pos + 1 && line.get(digits) == Some('.') {
      // Only a single digit may take a decimal point without a fraction.
      i = digits + 1
    } else if digits > pos {
      i = digits
    } else {
      return None
    }
    if line.get(i) is Some('e' | 'E') {
      let n = if line.get(i + 1) is Some('+' | '-') { i + 2 } else { i + 1 }
      if line.get(n) is Some(c) && digit(c) {
        i = @lexer.take_while(line, n + 1, digit)
      }
    }
  }
  if line.get(i) is Some('l' | 'L' | 'd' | 'D') {
    i += 1
  }
  if line.get(i)
    is Some('k' | 'K' | 'm' | 'M' | 'g' | 'G' | 't' | 'T' | 'p' | 'P') &&
    line.get(i + 1) is Some('b' | 'B') {
    i += 2
  }
  Some(i)
}

///|
/// Check a finite word list, including its following ASCII boundary.
/// A failed candidate only needs one code unit beyond the longest entry.
fn listed_end(
  line : String,
  pos : Int32,
  entries : Set[String],
  longest : Int32,
  accept : (UInt16) -> Bool,
) -> Int32? {
  let limit = (pos + longest + 1).min(line.length())
  let end = for i = pos + 1; i < limit; i = i + 1 {
    if !accept(line[i]) {
      break i
    }
  } nobreak {
    limit
  }
  if end - pos <= longest &&
    entries.contains(line[pos:end].to_owned().to_lower()) {
    Some(end)
  } else {
    None
  }
}

///|
fn literal(line : String, pos : Int32) -> (Int32, String)? {
  guard line.get(pos) is Some(c) else { return None }
  let next = line.get(pos + 1)
  if (digit(c) || c == '.') && number_end(line, pos) is Some(end) {
    return Some((end, "number"))
  }
  if c == '-' && next is Some('a'..<='z' | 'A'..<='Z') {
    if listed_end(line, pos, word_operators, 13, @lexer.ascii_word) is Some(end) {
      return Some((end, "operator"))
    }
  }
  if (c is ('+' | '-' | '*' | '/' | '%') && next == Some('=')) ||
    (c is ('+' | '-' | '.') && next == Some(c)) {
    return Some((pos + 2, "operator"))
  }
  if c
    is ('+' | '-' | '*' | '&' | '^' | '%' | ':' | '=' | '!' | '|' | '/' | '>') ||
    (c == '<' && next != Some('#')) {
    return Some((pos + 1, "operator"))
  }
  if c is ('A'..<='Z' | 'a'..<='z' | '_') {
    if c != '_' &&
      next == Some(':') &&
      !(line.get(pos + 2) is Some(n) && name_char(n)) {
      return Some((pos + 2, "builtin"))
    }
    let end = @lexer.take_while(line, pos + 1, name_char)
    // Regex word boundaries can backtrack past trailing dashes in identifiers.
    let mut word_end = end
    while line[word_end - 1] == '-' {
      word_end -= 1
    }
    let style = if end == word_end && end - pos <= 33 {
      let word = line[pos:end].to_owned().to_lower()
      if keywords.contains(word) {
        "keyword"
      } else if builtins.contains(word) {
        "builtin"
      } else {
        "identifier"
      }
    } else {
      "identifier"
    }
    return Some((word_end, style))
  }
  if c == '$' {
    if next is Some('$' | '?' | '^' | '_') &&
      !(line.get(pos + 2) is Some(n) && name_char(n)) {
      return Some((pos + 2, "builtin"))
    }
    if listed_end(line, pos, builtins, 33, name_char) is Some(end) {
      return Some((end, "builtin"))
    }
  }
  if c == '?' && !(next is Some(n) && name_char(n)) {
    return Some((pos + 1, "builtin"))
  }
  if c == '@' && next is Some('(' | '{') {
    return Some((pos + 2, "punctuation"))
  }
  if c is ('[' | ']' | '{' | '}' | ',' | ';' | '`' | '\\' | '.') {
    return Some((pos + 1, "punctuation"))
  }
  None
}
