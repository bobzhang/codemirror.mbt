///|
/// Whether the text contains a right-to-left character (Hebrew, Arabic,
/// Syriac, Thaana, NKo, Samaritan, Mandaic and extended Arabic).
fn has_rtl_char(str : String) -> Bool {
  for i in 0..<str.length() {
    let c = str[i].to_int()
    if (c >= 0x0590 && c <= 0x05f4) ||
      (c >= 0x0600 && c <= 0x06ff) ||
      (c >= 0x0700 && c <= 0x08ac) {
      return true
    }
  }
  false
}
