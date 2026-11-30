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

///|
test "history can delete and restore more text than fits in one JS string" {
  let line = "a".repeat(1024 * 1024)
  let doc = Document::new("")
  // Share immutable fixture lines to exercise the JS size limit in CI
  // without allocating half a GiB to construct the input.
  for i in 0..<512 {
    doc.lines.push("")
    doc.lines[i] = line
  }
  doc.replace_range(
    "",
    @selection.Pos::new(0, 0),
    to=@selection.Pos::new(512, 0),
  )
  assert_eq(doc.get_value(), "")
  doc.undo()
  assert_eq(doc.line_count(), 513)
  assert_eq(doc.get_line(0), Some(line))
  assert_eq(doc.get_line(511), Some(line))
  assert_eq(doc.get_line(512), Some(""))
  doc.redo()
  assert_eq(doc.get_value(), "")
}
