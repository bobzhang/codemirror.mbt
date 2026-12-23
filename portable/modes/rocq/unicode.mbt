// Identifiers in Rocq are Unicode letters and `_`, followed by letters,
// digits, marks and `'` (clib/unicode.ml). Outside ASCII, the ranges below
// are the symbols, punctuation and spaces that end an identifier; everything
// else counts as a letter.

///|
/// The scalar at `pos` and its width. A lone surrogate stands for itself.
fn scalar(line : String, pos : Int32) -> (Int32, Int32) {
  let unit = line[pos]
  if unit is (0xD800..<=0xDBFF) &&
    line.get(pos + 1) is Some(low) &&
    low is (0xDC00..<=0xDFFF) {
    (0x10000 + ((unit.to_int() - 0xD800) << 10) + (low.to_int() - 0xDC00), 2)
  } else {
    (unit.to_int(), 1)
  }
}

///|
fn symbol(code : Int32) -> Bool {
  match code {
    // Latin-1 punctuation and signs, apart from ª ² ³ µ ¹ º ¼ ½ ¾
    0x80..<=0xA9 | 0xAB..<=0xB1 | 0xB4 | 0xB6..<=0xB8 | 0xBB | 0xBF => true
    0xD7 | 0xF7 => true
    // General punctuation, currency, and the signs among letterlike symbols
    0x2000..<=0x206F | 0x207A..<=0x207E | 0x208A..<=0x208E => true
    0x20A0..<=0x20CF | 0x2100 | 0x2101 | 0x2104 | 0x2118 | 0x2122 => true
    // Arrows, mathematical operators, technical and geometric shapes
    0x2190..<=0x245F | 0x2500..<=0x2BFF => true
    0x2E00..<=0x2E7F | 0x3000..<=0x3004 | 0x3008..<=0x3020 => true
    0xFE10..<=0xFE6F | 0xFF01..<=0xFF0F | 0xFF1A..<=0xFF20 => true
    0xFEFF | 0xD800..<=0xDFFF => true
    // Emoji and other pictographs
    0x1F000..<=0x1FAFF => true
    _ => false
  }
}

///|
/// Characters that continue an identifier and cannot start one.
fn trailing_only(code : Int32) -> Bool {
  match code {
    '0'..<='9' | '\'' => true
    // Superscript and subscript digits, fractions, combining marks
    0xB2 | 0xB3 | 0xB9 | 0xBC..<=0xBE => true
    0x0300..<=0x036F | 0x2070 | 0x2074..<=0x2079 | 0x2080..<=0x2089 => true
    0x20D0..<=0x20FF | 0x2150..<=0x2189 | 0x2460..<=0x24FF => true
    _ => false
  }
}

///|
fn word_start(line : String, pos : Int32) -> Bool {
  guard line.get(pos) is Some(unit) else { return false }
  if unit < 0x80 {
    return unit is ('a'..<='z' | 'A'..<='Z' | '_')
  }
  let (code, _) = scalar(line, pos)
  !symbol(code) && !trailing_only(code)
}

///|
fn word_end(line : String, start : Int32) -> Int32 {
  let mut pos = start
  while line.get(pos) is Some(unit) {
    if unit < 0x80 {
      guard @lexer.ascii_word(unit) || unit == '\'' else { break }
      pos += 1
    } else {
      let (code, width) = scalar(line, pos)
      guard !symbol(code) else { break }
      pos += width
    }
  }
  pos
}
