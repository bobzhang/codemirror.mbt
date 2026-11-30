///|
test "construction preserves blank lines and normalizes all three line endings" {
  let empty = @text.Document::new("")
  assert_eq(empty.line_count(), 1)
  assert_eq(empty.get_line(0), Some(""))
  let doc = @text.Document::new("\rA😀\r\n\nB\r")
  assert_eq(doc.line_count(), 5)
  assert_eq(doc.get_line(-1), None)
  assert_eq(doc.get_line(1), Some("A😀"))
  assert_eq(doc.get_line(4), Some(""))
  assert_eq(doc.get_line(5), None)
  assert_eq(doc.get_value(), "\nA😀\n\nB\n")
  assert_eq(doc.get_value(line_sep="|"), "|A😀||B|")
}

///|
test "ranges clip to the document, use whole scalars and retain empty lines" {
  let doc = @text.Document::new("a😀z\r\n\n尾\r")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  assert_eq(doc.get_range(p(-1, 50), p(99, -1)), doc.get_value())
  assert_eq(doc.get_range(p(0, 2), p(0, 3)), "😀")
  assert_eq(doc.get_range(p(0, 1), p(0, 2)), "")
  assert_eq(doc.get_range(p(0, 2), p(0, 2)), "")
  assert_eq(doc.get_range(p(0, 3), p(2, 1), line_sep="|"), "z||尾")
  assert_eq(doc.get_range(p(0, 9), p(2, -7)), "\n\n")
  assert_eq(doc.get_range(p(2, 0), p(0, 3)), "")
  assert_eq(doc.get_range(p(0, 3), p(0, 1)), "")
}
