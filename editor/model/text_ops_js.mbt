// String splitting on JavaScript: the native calls, which V8 runs much faster
// than the portable versions in text_ops.mbt.

///|
/// `String.prototype.split` with a non-empty literal separator. While `core`
/// runs only on JavaScript this is the native call, which is about twice as
/// fast as the portable `split_portable`. When the document code moves out of
/// `core`, the JS build keeps this and other backends use `split_portable`.
fn js_split(s : String, sep : String) -> Array[String] {
  @js.str_split(s, sep)
}

///|
/// Split at "\r\n", "\r" or "\n", keeping empty lines (including a final
/// one). While `core` runs only on JavaScript this is the regexp split, which
/// V8 runs far faster than a code-unit scan on long ASCII lines. When the
/// document code moves out of `core`, other backends use
/// `split_lines_portable`.
pub fn split_lines_auto(s : String) -> Array[String] {
  split_lines_re.split(s)
}

///|
let split_lines_re : @js.RegExp = @js.RegExp::new("\\r\\n?|\\n")
