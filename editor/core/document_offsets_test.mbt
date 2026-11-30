///|
test "document offsets follow a nonzero first line through edits and undo" {
  let doc = @core.Doc::new("a😀\r\n\r\n尾", first_line=7, line_sep="\r\n")
  fn check(offset : Int32, line : Int32, ch : Int32, canonical : Int32) raise {
    let pos = doc.pos_from_index(offset)
    assert_eq((pos.line, pos.ch), (line, ch))
    assert_eq(doc.index_from_pos(pos), canonical)
  }
  check(0, 7, 0, 0)
  check(4, 7, 3, 3)
  check(6, 8, 0, 5)
  check(8, 9, 1, 8)
  doc.replace_range("中", @core.Pos::new(7, 1), to=@core.Pos::new(9, 0))
  check(2, 7, 2, 2)
  check(8, 7, 3, 3)
  doc.undo()
  check(7, 9, 0, 7)
}

///|
test "offsets traverse multiple leaves of the document tree" {
  let lines = Array::makei(1500, i => if i % 3 == 0 { "😀" } else { "" })
  let doc = @core.Doc::from_lines(lines, first_line=70)
  let mut start = 0
  for i, line in lines {
    let pos = doc.pos_from_index(start)
    assert_eq((pos.line, pos.ch), (70 + i, 0))
    assert_eq(
      doc.index_from_pos(@core.Pos::new(70 + i, 20)),
      start + line.length(),
    )
    start += line.length() + 1
  }
}
