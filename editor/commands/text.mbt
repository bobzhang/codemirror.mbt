// The character classes the editing commands use, as upstream's helpers
// define them. On JavaScript they are upstream's own expressions
// (text_js.mbt); on native and wasm-gc, the portable versions below, which
// text_wbtest.mbt checks against JavaScript for every code unit.

///|
/// Whether `ch` is a word character (upstream's `isWordCharBasic`): it has
/// an ASCII letter, digit or `_`, or it sorts after U+0080 and either has
/// case or is in one of the scripts without case that count as words.
pub fn is_word_char_basic(ch : String) -> Bool {
  word_char_basic(ch)
}

///|
/// Whether `ch` is an extending (combining) character (upstream's
/// `isExtendingChar`): its first code unit is at least U+0300 and it has an
/// extending code unit.
pub fn is_extending_char(ch : String) -> Bool {
  extending_char(ch)
}

///|
/// The offset in `[0, str.length()]` reached from `pos` by skipping
/// extending code units in direction `dir` (upstream's
/// `skipExtendingChars`), unless `pos` is already outside it.
pub fn skip_extending_chars(str : String, pos : Int32, dir : Int32) -> Int32 {
  let mut pos = pos
  while (if dir < 0 { pos > 0 } else { pos < str.length() }) &&
        extending_unit_at(str, pos) {
    pos += dir
  }
  pos
}

///|
/// Whether `ch` has a whitespace code unit (JavaScript's `/\s/`).
pub fn is_space_char(ch : String) -> Bool {
  space_char(ch)
}

///|
/// The offset of the first code unit of `s` that is not whitespace, or -1
/// (`s.search(/\S/)`).
pub fn first_non_space(s : String) -> Int32 {
  non_space_index(s)
}

///|
/// Portable `s.search(/\S/)`.
#warnings("-unused_value")
fn non_space_index_portable(s : String) -> Int32 {
  for i in 0..<s.length() {
    if !@tokenizer.is_space(s.code_unit_at(i)) {
      return i
    }
  }
  -1
}

///|
/// Whether the code unit at `pos` is an extending character, as
/// `isExtendingChar(str.charAt(pos))` is.
fn extending_unit_at(s : String, pos : Int32) -> Bool {
  pos >= 0 && pos < s.length() && is_extending_unit(s.code_unit_at(pos))
}

///|
fn is_extending_unit(c : UInt16) -> Bool {
  // Nothing below U+0300 extends (the common case: ASCII and Latin text).
  guard c >= 0x0300 else { return false }
  // Binary search over the [low, high] pairs.
  let pairs = extending_ranges.length() / 2
  let mut lo = 0
  let mut hi = pairs
  while lo < hi {
    let mid = (lo + hi) / 2
    if c > extending_ranges[mid * 2 + 1] {
      lo = mid + 1
    } else if c < extending_ranges[mid * 2] {
      hi = mid
    } else {
      return true
    }
  }
  false
}

///|
/// Portable `isExtendingChar`.
#warnings("-unused_value")
fn extending_char_portable(ch : String) -> Bool {
  guard ch.length() > 0 && ch.code_unit_at(0).to_int() >= 768 else {
    return false
  }
  for i in 0..<ch.length() {
    if is_extending_unit(ch.code_unit_at(i)) {
      return true
    }
  }
  false
}

///|
/// Portable `/\s/.test(ch)`.
#warnings("-unused_value")
fn space_char_portable(ch : String) -> Bool {
  for i in 0..<ch.length() {
    if @tokenizer.is_space(ch.code_unit_at(i)) {
      return true
    }
  }
  false
}

///|
/// Portable `isWordCharBasic`.
#warnings("-unused_value")
fn word_char_basic_portable(ch : String) -> Bool {
  for i in 0..<ch.length() {
    if ch.code_unit_at(i) is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
      return true
    }
  }
  sorts_after_u80(ch) &&
  (
    @case_mapping.uppercase(ch) != @case_mapping.lowercase(ch) ||
    has_single_case_word_unit(ch)
  )
}

///|
/// `ch > "\x80"` in JavaScript's code-unit order (MoonBit orders strings by
/// length first).
fn sorts_after_u80(ch : String) -> Bool {
  guard ch.length() > 0 else { return false }
  let c = ch.code_unit_at(0).to_int()
  c > 0x80 || (c == 0x80 && ch.length() > 1)
}

///|
/// Whether `ch` has a code unit of upstream's `nonASCIISingleCaseWordChar`.
fn has_single_case_word_unit(ch : String) -> Bool {
  for i in 0..<ch.length() {
    let c = ch.code_unit_at(i).to_int()
    if c == 0x00DF ||
      c == 0x0587 ||
      (c >= 0x0590 && c <= 0x05F4) ||
      (c >= 0x0600 && c <= 0x06FF) ||
      (c >= 0x3040 && c <= 0x309F) ||
      (c >= 0x30A0 && c <= 0x30FF) ||
      (c >= 0x3400 && c <= 0x4DB5) ||
      (c >= 0x4E00 && c <= 0x9FCC) ||
      (c >= 0xAC00 && c <= 0xD7AF) {
      return true
    }
  }
  false
}

///|
/// `s.charAt(i)`: one code unit, or "" outside the string.
#warnings("-unused_value")
fn char_at_portable(s : String, i : Int32) -> String {
  if i >= 0 && i < s.length() {
    s.unsafe_view(start=i, end=i + 1).to_owned()
  } else {
    ""
  }
}
