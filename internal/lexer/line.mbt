///|
pub struct Input {
  line : String
  width : (UInt16) -> Int32
  lowercase_word : (Int32, Int32) -> String
}

///|
pub fn tokenize_line(
  line : String,
  read : (Input, Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  let input : Input = {
    line,
    width: @tokenizer.scalar_width,
    lowercase_word: (start, end) => {
      // These modes allow any first scalar followed by ASCII word characters.
      // U+212A is the only non-ASCII scalar JS lowercases to an ASCII letter.
      let word = line.clamped_view(start~, end~)
      match word {
        ['K', .. rest] => "k" + rest.to_owned().to_lower()
        _ => word.to_owned().to_lower()
      }
    },
  }
  @tokenizer.spans(line, pos => read(input, pos)).collect()
}

///|
pub fn ascii_word(c : UInt16) -> Bool {
  match c {
    'A'..<='Z' | 'a'..<='z' | '0'..<='9' | '_' => true
    _ => false
  }
}

///|
pub fn take_while(
  line : String,
  pos : Int32,
  accept : (UInt16) -> Bool,
) -> Int32 {
  for i = pos; i < line.length(); i = i + 1 {
    guard accept(line[i]) else { break i }
  } nobreak {
    line.length()
  }
}

///|
/// Read from just after the opener, or from a continuation line. The second
/// result indicates that an unescaped trailing backslash continues the string.
pub fn quoted_end(line : String, pos : Int32, quote : UInt16) -> (Int32, Bool) {
  let mut escaped = false
  for i in pos..<line.length() {
    let c = line[i]
    if c == quote && !escaped {
      return (i + 1, false)
    }
    escaped = !escaped && c == '\\'
  }
  (line.length(), escaped)
}

///|
/// Run every token transition of a code-unit scanner, including a transition
/// starting on a trailing surrogate. The scalar takes its first unit's style.
pub fn spans_from_code_units(
  line : String,
  read : (Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  let spans : Array[@tokenizer.Span] = []
  let mut start = 0
  for pos = 0; pos < line.length(); {
    let (end, style) = read(pos)
    guard pos < end && end <= line.length() else {
      abort("invalid token end offset")
    }
    let aligned = if end < line.length() && line[end].is_trailing_surrogate() {
      end + 1
    } else {
      end
    }
    if aligned > start {
      spans.push({ start, end: aligned, style, })
      start = aligned
    }
    continue end
  }
  spans
}

///|
/// Extract a JS slice for token classification without discarding unmatched
/// boundary code units. Each unmatched unit becomes one replacement character.
pub fn scalar_slice(line : String, start : Int32, end : Int32) -> String {
  let i = if start < 0 {
    (line.length() + start).max(0)
  } else {
    start.min(line.length())
  }
  let j = if end < 0 {
    (line.length() + end).max(0)
  } else {
    end.min(line.length())
  }
  guard j > i else { return "" }
  // A raw callback can start or end inside a scalar. Preserve the unmatched
  // unit as a replacement for word lookup without constructing invalid UTF-16.
  let split_start = line[i].is_trailing_surrogate()
  let split_end = j < line.length() && line[j].is_trailing_surrogate()
  if split_start || split_end {
    let lo = if split_start { i + 1 } else { i }
    let hi = if split_end { j - 1 } else { j }
    (if split_start { "�" } else { "" }) +
    line[lo:hi].to_owned() +
    (if split_end { "�" } else { "" })
  } else {
    line[i:j].to_owned()
  }
}

///|
/// Overlay one stream of raw tokens on another. Each reader advances at its
/// own boundaries and can return an empty transition before its next token.
pub fn overlay_spans(
  line : String,
  read_base : (Int32) -> (Int32, String?),
  read_overlay : (Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  let mut base = (0, None)
  let mut overlay = (0, None)
  spans_from_code_units(line, pos => {
    while base.0 == pos {
      base = read_base(pos)
    }
    while overlay.0 == pos {
      overlay = read_overlay(pos)
    }
    (
      base.0.min(overlay.0),
      match overlay.1 {
        Some(_) as style => style
        None => base.1
      },
    )
  })
}
