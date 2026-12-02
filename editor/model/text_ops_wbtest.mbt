///|
/// Compare the portable helpers with the real JavaScript `slice` and
/// `split`.
test "js_slice and split_portable match JavaScript" {
  let high = (0xd83d).unsafe_to_char().to_string()
  let low = (0xde00).unsafe_to_char().to_string()
  let s = "a" + high + low + "bc"
  let offsets = [-10, -3, -1, 0, 1, 2, 3, 5, 6, 10]
  for a in offsets {
    for b in offsets {
      assert_eq(js_slice(s, a, b), @js.str_slice(s, a, b))
    }
  }
  for text in ["", "a,b", ",a,,b,", "abc", "a\r\nb\r\n", ",,"] {
    for sep in [",", "\r\n", "abc", "zz"] {
      assert_eq(split_portable(text, sep), @js.str_split(text, sep))
    }
  }
}

///|
test "split_lines_portable matches the JavaScript regexp split" {
  let re = @js.RegExp::new("\\r\\n?|\\n")
  for
    text in [
      "", "a", "a\nb", "a\r\nb", "a\rb", "\n", "\r\n\r\n", "a\n\rb\r", "x\r\r\ny\n",
    ] {
    assert_eq(split_lines_portable(text), re.split(text))
  }
}
