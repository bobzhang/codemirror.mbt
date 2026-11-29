///|
priv struct Cursor {
  line : String
  mut pos : Int32
  mut start : Int32
  column : () -> Int32
  indentation : () -> Int32
}

///|
fn index_at(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
let longest_word : Int32 = bif_words
  .iter()
  .fold(init=0, (n, w) => n.max(w.length()))

///|
fn Cursor::current(s : Cursor) -> String {
  // Only grammar markers and fixed vocabulary are used by the token stack.
  let start = index_at(s.line, s.start)
  let end = index_at(s.line, s.pos)
  let len = end - start
  if len <= 0 ||
    len > longest_word ||
    s.line[start].is_trailing_surrogate() ||
    s.line[end - 1].is_leading_surrogate() {
    ""
  } else {
    s.line[start:end].to_owned()
  }
}

///|
fn Cursor::next(s : Cursor) -> UInt16? {
  let c = s.line.get(s.pos)
  if s.pos < s.line.length() {
    s.pos += 1
  }
  c
}

///|
fn Cursor::run(s : Cursor, accept : (UInt16) -> Bool) -> Bool {
  let old = s.pos
  if old >= 0 && old < s.line.length() {
    s.pos = @lexer.take_while(s.line, old, accept)
  }
  s.pos > old
}

///|
fn upper(c : UInt16) -> Bool {
  c is ('A'..<='Z' | '_' | 0xd8..<=0xde | 0xc0..<=0xd6)
}

///|
fn lower(c : UInt16) -> Bool {
  c is ('a'..<='z' | 0xdf..<=0xf6 | 0xf8..<=0xff)
}

///|
fn name_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || upper(c) || lower(c)
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn radix(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='z' | 'A'..<='Z')
}

///|
fn word_after(line : String) -> String {
  let end = match line.get(0) {
    Some(',' | '}' | ']' | ')' | '(') => 1
    Some('>') if line.get(1) == Some('>') => 2
    Some('|') => @lexer.take_while(line, 1, c => c == '|')
    Some('a'..<='z') => @lexer.take_while(line, 1, c => c is ('a'..<='z'))
    _ => 0
  }
  line[0:end].to_owned()
}

///|
fn Cursor::quote(s : Cursor, q : UInt16) -> Bool {
  s.pos = s.pos.max(0)
  while s.pos < s.line.length() {
    let c = s.next()
    if c == Some(q) {
      return true
    }
    if c == Some('\\') {
      ignore(s.next())
    }
  }
  false
}

///|
fn Cursor::attribute(s : Cursor) -> Bool {
  let start = index_at(s.line, s.pos)
  if s.line.get(start) != Some('-') {
    return false
  }
  let name = @tokenizer.whitespace_end(s.line, start + 1)
  if s.line.get(name) is Some(c) && lower(c) {
    s.pos += @lexer.take_while(s.line, name + 1, name_char) - start
    return true
  }
  false
}

///|
fn escape_end(line : String, pos : Int32) -> Int32 {
  match line.get(pos) {
    Some('0'..<='7') => {
      let mut end = pos + 1
      while end - pos < 3 && line.get(end) is Some('0'..<='7') {
        end += 1
      }
      end
    }
    Some(
      'b'
      | 'd'
      | 'e'
      | 'f'
      | 'n'
      | 'r'
      | 's'
      | 't'
      | 'v'
      | '\\'
      | '"'
      | '\'',
    ) => pos + 1
    Some('^') if line.get(pos + 1) is Some('a'..<='z' | 'A'..<='Z') => pos + 2
    Some('x') if line.get(pos + 1) is Some(c) &&
      radix(c) &&
      line.get(pos + 2) is Some(d) &&
      radix(d) => pos + 3
    Some('x') if line.get(pos + 1) == Some('{') => {
      let end = @lexer.take_while(line, pos + 2, radix)
      if end > pos + 2 && line.get(end) == Some('}') {
        end + 1
      } else {
        pos
      }
    }
    _ => pos
  }
}

///|
fn Cursor::arity(s : Cursor, tail : Int32) -> Bool {
  if s.line.get(tail) != Some('/') {
    return false
  }
  let digits = @tokenizer.whitespace_end(s.line, tail + 1)
  if s.line.get(digits) is Some(c) && digit(c) {
    s.pos += digits + 1 - index_at(s.line, s.pos)
    true
  } else {
    false
  }
}

///|
fn Cursor::punct(
  s : Cursor,
  words : Array[String],
  eligible : String,
  greedy : Bool,
) -> Bool {
  let len = s.line.length()
  let from = index_at(s.line, s.start)
  if index_at(s.line, s.pos) - from != 1 ||
    !eligible.contains_code_unit(s.line[from]) {
    return false
  }
  if s.pos > len && !greedy {
    s.pos -= 1
    return false
  }
  if s.pos < 0 || s.pos > len {
    if greedy && words.contains(s.current()) {
      return true
    }
    if s.pos > len {
      s.pos = len
    }
    return false
  }
  // Every word has at most three units. Choosing the longest matching word
  // avoids walking and backing over a whole run of unrelated operators.
  let mut length = 0
  for word in words {
    let n = word.length()
    if n <= len - from &&
      n > length &&
      s.line.unsafe_range_equal(start=from, word, other_start=0, len=n) {
      length = n
      if !greedy {
        break
      }
    }
  }
  if length > 0 {
    s.pos = from + length
    true
  } else {
    false
  }
}
