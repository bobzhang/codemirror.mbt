///|
test "repeated newline appends grow the line array amortized" {
  let doc = Document::new("")
  let mut growths = 0
  for i in 0..<1024 {
    let before = doc.lines.capacity()
    doc.replace_range("\n", @selection.Pos::new(i, 0))
    if doc.lines.capacity() > before {
      growths += 1
    }
  }
  assert_eq(doc.line_count(), 1025)
  assert_true(growths < 64)
  doc.replace_range(
    "ok",
    @selection.Pos::new(0, 0),
    to=@selection.Pos::new(1024, 0),
  )
  assert_eq(doc.get_value(), "ok")
}
