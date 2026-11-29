///|
pub struct State {
  priv mut quoted : Bool
}

///|
pub fn State::new() -> State {
  { quoted: false, }
}

///|
fn word_char(ch : UInt16) -> Bool {
  !(ch
  is ('|'
  | '!'
  | '+'
  | '-'
  | '*'
  | '?'
  | '~'
  | '^'
  | '&'
  | ':'
  | '('
  | ')'
  | '['
  | ']'
  | '{'
  | '}'
  | '"'
  | '\\')) &&
  !@tokenizer.is_space(ch)
}

///|
fn canonical_number(word : StringView) -> Bool {
  let mut input = word
  if word.length() > 17 {
    // The signs in canonical exponential notation are separate Solr operators,
    // so a canonical numeric word here must be a fixed-point decimal.
    let mut point = word.length()
    let mut first = word.length()
    let mut last = -1
    for i in 0..<word.length() {
      match word[i] {
        '0' => ()
        '1'..<='9' => {
          first = first.min(i)
          last = i
        }
        '.' if point == word.length() => point = i
        _ => return false
      }
    }
    guard last >= 0 && (word[0] != '0' || point == 1) else { return false }
    if point == word.length() {
      guard point <= 21 else { return false }
    } else {
      guard last == word.length() - 1 else { return false }
    }
    let crosses_point = first < point && point < last
    let digits = last - first + 1 - (if crosses_point { 1 } else { 0 })
    guard digits <= 17 else { return false }
    // Keep the decimal converter on its short-significand path. Preserve the
    // exact original value, including significant zeroes within a fraction.
    if word.length() > 19 {
      let coefficient = word[first:last + 1]
      let coefficient = if crosses_point {
        coefficient.replace_all(old=".", new="")
      } else {
        coefficient
      }
      let exponent = point - last - (if point > last { 1 } else { 0 })
      let compact = coefficient.to_owned() + "e" + exponent.to_string()
      input = compact[:]
    }
  }
  try @string.parse_double(input) catch {
    _ => false
  } noraise {
    n => n.to_string()[:] == word
  }
}

///|
fn word_style(line : String, start : Int32, end : Int32) -> String {
  // A canonical binary64 has at most 17 significant digits. Its longest
  // fixed-point spelling has "0." followed by five zeroes and 17 digits.
  if end - start <= 24 && line[start] <= 0x7F {
    let word = line[start:end]
    if word.equal_ignore_ascii_case("OR") ||
      word.equal_ignore_ascii_case("AND") ||
      word.equal_ignore_ascii_case("NOT") ||
      word.equal_ignore_ascii_case("TO") {
      return "operator"
    }
    if word == "NaN" || word == "Infinity" {
      return "number"
    }
    if line[start] is ('0'..<='9') && canonical_number(word) {
      return "number"
    }
  }
  if end < line.length() && line[end] == ':' {
    "field"
  } else {
    "string"
  }
}

///|
fn State::read(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos >= 0 && pos < line.length() && @tokenizer.is_space(line[pos]) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let mut i = pos
  if !self.quoted {
    // At a temporary end-of-stream, the upstream word callback returns string.
    guard i < line.length() else { return (i, Some("string")) }
    // A backed-up StringStream returns an empty character until offset zero.
    guard i >= 0 else { return (i + 1, None) }
    let ch = line[i]
    i += 1
    match ch {
      '"' => self.quoted = true
      '+' => return (i, Some("operator positive"))
      '-' => return (i, Some("operator negative"))
      '^' => return (i, Some("operator boost"))
      '|' | '&' => {
        if i < line.length() && line[i] == ch {
          i += 1
        }
        return (i, Some("operator"))
      }
      '!' | '*' | '?' | '~' => return (i, Some("operator"))
      _ if word_char(ch) => {
        while i < line.length() && word_char(line[i]) {
          i += 1
        }
        return (i, Some(word_style(line, pos, i)))
      }
      _ => return (i, None)
    }
  }
  let mut escaped = false
  i = i.max(0)
  while i < line.length() {
    let ch = line[i]
    i += 1
    if ch == '"' && !escaped {
      break
    }
    escaped = ch == '\\' && !escaped
  }
  self.quoted = escaped
  (i, Some("string"))
}

///|
/// Highlight a query line, retaining strings continued by a trailing backslash.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => self.read(line, pos)).collect()
}

///|
/// Return line-relative UTF-16 token spans for a Solr query.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
