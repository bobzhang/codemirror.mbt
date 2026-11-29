///|
/// ECMAScript WhiteSpace and LineTerminator, as matched by StringStream.eatSpace.
fn is_space(c : UInt16) -> Bool {
  match c {
    0x0009..<=0x000D
    | 0x0020
    | 0x00A0
    | 0x1680
    | 0x2000..<=0x200A
    | 0x2028
    | 0x2029
    | 0x202F
    | 0x205F
    | 0x3000
    | 0xFEFF => true
    _ => false
  }
}

///|
pub fn whitespace_end(text : String, start : Int32) -> Int32 {
  let mut i = start
  while text.get(i) is Some(c) && is_space(c) {
    i += 1
  }
  i
}
