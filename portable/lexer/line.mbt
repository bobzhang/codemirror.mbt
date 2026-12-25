///|
pub struct Input {
  line : String
  width : (UInt16) -> Int32
  lowercase_word : (Int32, Int32) -> String
}

///|
/// Construct the input for one scanner call using the host's character width
/// and token-text case conversion.
#alias(new, pending_deprecated="Use `Input(...)` instead")
pub fn Input::Input(
  line : String,
  width~ : (UInt16) -> Int32,
  lowercase_word~ : (Int32, Int32) -> String,
) -> Input {
  { line, width, lowercase_word, }
}

///|
pub fn tokenize_line(
  line : String,
  read : (Input, Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  let input = Input::new(line, width=@tokenizer.scalar_width, lowercase_word=(
    start,
    end,
  ) => {
    // These modes allow any first scalar followed by ASCII word characters.
    // U+212A is the only non-ASCII scalar JS lowercases to an ASCII letter.
    let word = line.clamped_view(start~, end~)
    match word {
      ['K', .. rest] => "k" + rest.to_owned().to_lower()
      _ => word.to_owned().to_lower()
    }
  })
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

///|
/// The current token in a bounded fragment. The host's token start may fall
/// before the fragment. Negative physical positions follow String.slice,
/// using the visible right edge of the input.
pub fn token_view(
  fragment : StringView,
  start : Int32,
  end : Int32,
) -> StringView {
  let offset = fragment.start_offset()
  let limit = offset + fragment.length()
  let resolve = (relative : Int32) => {
    let raw = offset + relative.min(fragment.length())
    if raw < 0 {
      (limit + raw).max(0)
    } else {
      raw
    }
  }
  let last = resolve(end)
  fragment.data().unsafe_view(start=resolve(start).min(last), end=last)
}

///|
/// The physical token text with any unmatched UTF-16 boundary units replaced.
pub fn token_text(fragment : StringView, start : Int32, end : Int32) -> String {
  let token = token_view(fragment, start, end)
  let from = token.start_offset()
  scalar_slice(token.data(), from, from + token.length())
}

///|
/// Column for a raw token start on an editor-clipped line. Each position past
/// the visible right edge has width one, even if the hidden suffix has tabs.
pub fn token_column(line : @tokenizer.Line, start : Int32) -> Int32 {
  let column = line.column(start)
  if start > line.text.length() {
    let extra = start - line.text.length()
    column.min(@int.MAX_VALUE - extra) + extra
  } else {
    column
  }
}

///|
/// Drive a CodeMirror callback with a stable token start. A retry resumes
/// from the cursor the previous transition returned, including a rewind.
pub fn spans_from_raw_tokens(
  line : String,
  read : (Int32, Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  spans_from_code_units(line, start => {
    let mut pos = start
    for _ in 0..<10 {
      let (end, style) = read(start, pos)
      if end > start {
        break (end, style)
      }
      pos = end
    } nobreak {
      abort("mode did not advance")
    }
  })
}

///|
/// Run a raw scanner on the editor's complete visible prefix. The scanner
/// receives absolute physical offsets. Its public reader uses offsets local
/// to the supplied segment, including signed starts and cursor rewinds.
pub fn absolute_line_reader(
  source : @tokenizer.Line,
  open_ : (StringView, Int32) -> (Int32, Int32) -> (Int32, String?),
) -> (Int32, Int32) -> (Int32, String?) {
  let fragment = source.physical_view()
  let offset = fragment.start_offset()
  let window = fragment
    .data()
    .unsafe_view(start=0, end=offset + fragment.length())
  let read = open_(window, offset)
  if offset == 0 {
    return read
  }
  (start, pos) => {
    let (end, style) = read(offset + start, offset + pos)
    (end - offset, style)
  }
}

///|
/// Return the end of a code-unit run in a bounded input view.
pub fn take_while_view(
  line : StringView,
  pos : Int32,
  accept : (UInt16) -> Bool,
) -> Int32 {
  for i = pos; i < line.length(); i = i + 1 {
    guard accept(line[i]) else { break i }
  } nobreak {
    line.length()
  }
}
