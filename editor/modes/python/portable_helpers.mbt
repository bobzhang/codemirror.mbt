///|
fn is_ascii_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
/// Portable equivalent of JavaScript's `parseFloat` for Python's string
/// `version` option. Native and Wasm-GC use it; JavaScript tests cross-check
/// it against `@js.parse_float`.
#warnings("-unused_value")
fn parse_version_portable(s : String) -> Double {
  let len = s.length()
  let start = @tokenizer.whitespace_end(s, 0)
  let mut i = start
  let mut neg = false
  if i < len && s.code_unit_at(i) is ('+' | '-') {
    neg = s.code_unit_at(i) == '-'
    i += 1
  }
  if s.unsafe_view(start=i, end=len).has_prefix("Infinity") {
    return if neg { @double.neg_infinity } else { @double.infinity }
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
  guard has_digit else { return @double.not_a_number }
  let mut exp_neg = false
  if i < len && s.code_unit_at(i) is ('e' | 'E') {
    let exp_start = i
    i += 1
    if i < len && s.code_unit_at(i) is ('+' | '-') {
      exp_neg = s.code_unit_at(i) == '-'
      i += 1
    }
    let digits_start = i
    while i < len && is_ascii_digit(s.code_unit_at(i)) {
      i += 1
    }
    if i == digits_start {
      i = exp_start
      exp_neg = false
    }
  }
  @string.parse_double(s.unsafe_view(start~, end=i)) catch {
    _ =>
      if exp_neg {
        if neg {
          -0.0
        } else {
          0.0
        }
      } else if neg {
        @double.neg_infinity
      } else {
        @double.infinity
      }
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
/// Portable word-list matcher for Python's `extra_keywords` / `extra_builtins`
/// when an entry is not a plain ASCII identifier. Unlike JavaScript (which
/// splices entries into a `RegExp`), entries are matched literally followed by
/// an ASCII `\b` boundary relative to the slice starting at `pos`.
#warnings("-unused_value")
fn word_pattern_portable(words : Array[String]) -> @shared.Matcher {
  (line, pos) => {
    let len = line.length()
    let from = if pos < 0 { (len + pos).max(0) } else { pos.min(len) }
    let tail = line.unsafe_view(start=from, end=len)
    for w in words {
      if tail.has_prefix(w) {
        let end = from + w.length()
        let before_word = end > from && is_ascii_word_at(line, end - 1)
        if before_word != is_ascii_word_at(line, end) {
          return Some(w.length())
        }
      }
    }
    None
  }
}
