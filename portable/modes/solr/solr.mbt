///|
/// Fork the scanner at its current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
struct State {
  mut quoted : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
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
// Every power from 10^0 through 10^22 is exactly representable in binary64.
let powers_of_ten : Array[Double] = {
  let values = [1.0]
  for _ in 0..<22 {
    values.push(values[values.length() - 1] * 10.0)
  }
  values
}

///|
fn scale_decimal(n : Double, exponent : Int32) -> Double {
  if exponent >= 0 {
    n * powers_of_ten[exponent]
  } else {
    n / powers_of_ten[-exponent]
  }
}

///|
fn canonical_number(word : StringView) -> Bool {
  // The signs of exponential notation are separate Solr operators. Only
  // fixed-point decimal spellings can form one canonical numeric word.
  let len = word.length()
  let mut point = len
  let mut first = len
  let mut last = -1
  for i in 0..<len {
    match word[i] {
      '0' => ()
      '1'..<='9' => {
        first = first.min(i)
        last = i
      }
      '.' if point == len => point = i
      _ => return false
    }
  }
  if last < 0 {
    return word == "0"
  }
  guard word[0] != '0' || point == 1 else { return false }
  if point == len {
    guard len <= 21 else { return false }
    if len <= 15 {
      return true
    }
  } else {
    guard last == len - 1 && (word[0] != '0' || first <= 7) else {
      return false
    }
  }
  let digits = last -
    first +
    1 -
    (if first < point && point < last { 1 } else { 0 })
  guard digits <= 17 else { return false }
  let mut coefficient = 0UL
  for i in first..<(last + 1) {
    if i != point {
      coefficient = coefficient * 10UL + (word[i].to_int() - 48).to_uint64()
    }
  }
  let exponent = point - last - (if point > last { 1 } else { 0 })
  let rounded = coefficient.to_double()
  let scaled = scale_decimal(rounded, exponent)
  if scaled.to_string()[:] == word {
    return true
  }
  if exponent == 0 || rounded.to_uint64() == coefficient {
    return false
  }
  // The exact integer coefficient lies between two adjacent doubles. Scaling
  // by an exact power of ten is monotonic, so its correctly rounded decimal
  // value lies between their scaled images. Only a spelling match qualifies.
  let upward = rounded.to_uint64() < coefficient
  let other_bits = if upward {
    rounded.reinterpret_as_uint64() + 1UL
  } else {
    rounded.reinterpret_as_uint64() - 1UL
  }
  let limit = scale_decimal(other_bits.reinterpret_as_double(), exponent).reinterpret_as_uint64()
  let mut bits = scaled.reinterpret_as_uint64()
  while bits != limit {
    bits = if upward { bits + 1UL } else { bits - 1UL }
    if bits.reinterpret_as_double().to_string()[:] == word {
      return true
    }
  }
  false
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
/// Read one token at the current UTF-16 offset.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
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
  @tokenizer.spans(line, pos => self.read_token(line, pos)).collect()
}

///|
/// Return line-relative UTF-16 token spans for a Solr query.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
