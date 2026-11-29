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
    if line[start] is ('0'..<='9') {
      let value = try @string.parse_double(word) catch {
        _ => None
      } noraise {
        n => Some(n)
      }
      if value is Some(n) && n.to_string()[:] == word {
        return "number"
      }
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
    guard i < line.length() else { return (i, None) }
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
