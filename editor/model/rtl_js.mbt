///|
/// Whether the text contains a right-to-left character (Hebrew, Arabic,
/// Syriac, Thaana, NKo, Samaritan, Mandaic and extended Arabic). On V8 a
/// regexp rejects one-byte (Latin-1) strings without scanning them, which
/// keeps long ASCII lines cheap. The regexp is built from character codes so
/// the emitted bundle stays ASCII: MoonBit turns `\u` escapes into raw
/// characters, and a mis-decoded character range would be a syntax error.
extern "js" fn has_rtl_char(str : String) -> Bool =
  #|(() => {
  #|  const c = String.fromCharCode
  #|  const re = new RegExp("[" + c(0x590) + "-" + c(0x5f4) + c(0x600) + "-" + c(0x6ff) + c(0x700) + "-" + c(0x8ac) + "]")
  #|  return s => re.test(s)
  #|})()
