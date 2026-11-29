///|
pub fn editor_token(
  stream : @mode.StringStream,
  read : (Input, Int32) -> (Int32, String?),
) -> String? {
  // CodeMirror's current() uses stream.start, including in nested modes.
  // Its slice may contain half of a scalar and uses JS case conversion.
  let input : Input = {
    line: stream.string,
    width: _ => 1,
    lowercase_word: (_, end) => {
      @js.to_lower(@js.str_slice(stream.string, stream.start, end))
    },
  }
  let (end, style) = read(input, stream.pos)
  stream.pos = end
  style
}
