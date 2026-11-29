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
/// Embedded readers may start on either code unit. Keep the full token text
/// for suffix-sensitive word classes, replacing only unmatched boundary units.
pub fn scalar_slice(line : String, start : Int32, end : Int32) -> String {
  let index = (i : Int32) => {
    if i < 0 {
      (line.length() + i).max(0)
    } else {
      i.min(line.length())
    }
  }
  let a = index(start)
  let b = index(end)
  if b <= a {
    return ""
  }
  let cut_left = line[a].is_trailing_surrogate()
  let cut_right = line[b - 1].is_leading_surrogate()
  if !cut_left && !cut_right {
    return line[a:b].to_owned()
  }
  let first = a + (if cut_left { 1 } else { 0 })
  let last = b - (if cut_right { 1 } else { 0 })
  (if cut_left { "�" } else { "" }) +
  line[first:last].to_owned() +
  (if cut_right { "�" } else { "" })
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
