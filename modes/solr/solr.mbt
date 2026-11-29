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
  if word.length() >= 20 && word.iter().all(c => c is ('0'..<='9')) {
    // Fixed-point binary64 integers have at most 21 digits, of which at most
    // 17 are significant. Strip required trailing zeroes before parsing to
    // keep integer IDs on the short-decimal conversion path on every backend.
    guard word.length() <= 21 && word[0] != '0' else { return false }
    let mut digits = word.length()
    while digits > 1 && word[digits - 1] == '0' {
      digits -= 1
    }
    guard digits <= 17 else { return false }
    let compact = word[:digits].to_owned() +
      "e" +
      (word.length() - digits).to_string()
    input = compact[:]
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
