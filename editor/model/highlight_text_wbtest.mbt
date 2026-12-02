///|
test "next_line_class and strip_overlay_suffix match the regexps" {
  let samples = [
    "", "line-foo", "comment line-foo", "line-background-bar x", "a  line-x  line-y",
    "line-", "line- x", "line-background-", "line-background- y", "xline-foo", "a\u{A0}line-z",
    "a\tline-background-q\nrest", "string line-a.b", "\u{2028}line-k", "overlay x",
    "base overlay y z", "a overlay b\nc", "a overlay\tb", "overlay", "a  overlay b",
    "variable overlay ovl overlay x", "a\u{2028}b overlay c\u{2028}d",
  ]
  for s in samples {
    let js = next_line_class(s)
    let portable = next_line_class_portable(s)
    assert_eq(portable, js, msg=s)
    assert_eq(strip_overlay_suffix_portable(s), strip_overlay_suffix(s), msg=s)
  }
}

///|
test "duplicate line classes keep upstream's regexp numbering on JavaScript" {
  // The class is regexp source; with a non-capturing prefix, \\1 refers to
  // the class name's own group.
  assert_eq(has_line_class("abb", "a(b)\\1"), true)
  assert_eq(has_line_class("x abb y", "abb"), true)
  assert_eq(has_line_class("xabb", "abb"), false)
}
