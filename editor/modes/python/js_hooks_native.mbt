///|
fn pattern(_spec : @mode.ModeSpec, _key : String) -> @shared.Matcher? {
  None
}

///|
fn is_ascii_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn parse_version(s : String) -> Double {
  let len = s.length()
  let start = @tokenizer.whitespace_end(s, 0)
  let mut i = start
  if i < len && s.code_unit_at(i) is ('+' | '-') {
    i += 1
  }
  let mut has_digit = false
  while i < len && is_ascii_digit(s.code_unit_at(i)) {
    has_digit = true
    i += 1
  }
  if i < len && s.code_unit_at(i) == '.' {
    i += 1
    while i < len && is_ascii_digit(s.code_unit_at(i)) {
      has_digit = true
      i += 1
    }
  }
  guard has_digit else { return 3.0 }
  if i < len && s.code_unit_at(i) is ('e' | 'E') {
    let exp_start = i
    i += 1
    if i < len && s.code_unit_at(i) is ('+' | '-') {
      i += 1
    }
    let digits_start = i
    while i < len && is_ascii_digit(s.code_unit_at(i)) {
      i += 1
    }
    if i == digits_start {
      i = exp_start
    }
  }
  @string.parse_double(s.unsafe_view(start~, end=i)) catch {
    _ => 3.0
  }
}

///|
fn is_ascii_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
fn is_ascii_word_at(s : String, i : Int32) -> Bool {
  i >= 0 && i < s.length() && is_ascii_word(s.code_unit_at(i))
}

///|
fn word_pattern(words : Array[String]) -> @shared.Matcher {
  (line, pos) => {
    let len = line.length()
    let from = if pos < 0 { (len + pos).max(0) } else { pos.min(len) }
    let tail = line.unsafe_view(start=from, end=len)
    for w in words {
      if tail.has_prefix(w) {
        let end = from + w.length()
        if is_ascii_word_at(line, end - 1) != is_ascii_word_at(line, end) {
          return Some(w.length())
        }
      }
    }
    None
  }
}
