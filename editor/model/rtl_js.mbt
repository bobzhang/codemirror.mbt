///|
/// Whether the text contains a right-to-left character (Hebrew, Arabic,
/// Syriac, Thaana, NKo, Samaritan, Mandaic and extended Arabic). On V8 a
/// regexp rejects one-byte (Latin-1) strings without scanning them, which
/// keeps long ASCII lines cheap.
extern "js" fn has_rtl_char(str : String) -> Bool =
  #|(s) => /[֐-״؀-ۿ܀-ࢬ]/.test(s)
