// String splitting on the native and Wasm-GC backends.

///|
fn js_split(s : String, sep : String) -> Array[String] {
  split_portable(s, sep)
}

///|
/// Split at "\r\n", "\r" or "\n", keeping empty lines (including a final
/// one).
pub fn split_lines_auto(s : String) -> Array[String] {
  split_lines_portable(s)
}
