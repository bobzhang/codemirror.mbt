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

///|
test "standalone replacements agree with a flat string at every scalar boundary" {
  let original = "a😀\n\n尾z"
  let points = [
    (0, 0, 0),
    (0, 1, 1),
    (0, 3, 3),
    (1, 0, 4),
    (2, 0, 5),
    (2, 1, 6),
    (2, 2, 7),
  ]
  for (al, ac, ai) in points {
    for (bl, bc, bi) in points {
      for
        (input, normalized) in [
          ("", ""),
          ("甲", "甲"),
          ("\r\n", "\n"),
          ("a\r\nz\rx", "a\nz\nx"),
        ] {
        let doc = @text.Document::new(original)
        doc.replace_range(
          input,
          @selection.Pos::new(al, ac),
          to=@selection.Pos::new(bl, bc),
        )
        let expected = original[:ai.min(bi)].to_owned() +
          normalized +
          original[ai.max(bi):].to_owned()
        assert_eq(doc.get_value(), expected)
        doc.undo()
        assert_eq(doc.get_value(), original)
        doc.redo()
        assert_eq(doc.get_value(), expected)
      }
    }
  }
}

///|
test "successive insertions and deletions keep scalars and the empty document intact" {
  let doc = @text.Document::new("ab😀c")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  doc.replace_range("甲\n", p(0, 3))
  assert_eq(doc.get_value(), "ab甲\n😀c")
  doc.replace_range("", p(1, 2), to=p(1, 1))
  assert_eq(doc.get_value(), "ab甲\nc")
  doc.replace_range("", p(50, 0), to=p(-1, 50))
  assert_eq(doc.line_count(), 1)
  assert_eq(doc.get_line(0), Some(""))
  doc.replace_range("\r", p(0, 20))
  assert_eq(doc.get_value(), "\n")
}

///|
test "a cursor advances by UTF-16 units and snaps to a whole character" {
  let doc = @text.Document::new("a😀z")
  let p = ch => @selection.Pos::new(0, ch)
  assert_true(doc.selection().anchor == p(0))
  assert_true(doc.selection().empty())
  doc.set_selection(p(2))
  assert_true(doc.selection().head == p(1))
  doc.replace_range("🍐", p(2))
  assert_eq(doc.get_value(), "a🍐😀z")
  assert_true(doc.selection().head == p(3))
  assert_true(doc.selection().empty())
  doc.replace_range("", p(2), to=p(1))
  assert_true(doc.selection().head == p(3))
  doc.replace_range("", p(5), to=p(2))
  assert_eq(doc.get_value(), "az")
  assert_true(doc.selection().head == p(1))
}

///|
test "a backwards selection tracks edits to either side and across its endpoints" {
  let doc = @text.Document::new("ab\ncd\nef")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  doc.set_selection(p(2, 1), head=p(0, 1))
  doc.replace_range("X\r\n😀", p(0, 0))
  assert_true(doc.selection().anchor == p(3, 1))
  assert_true(doc.selection().head == p(1, 3))
  doc.replace_range("!", p(3, 2))
  assert_true(doc.selection().anchor == p(3, 1))
  assert_true(doc.selection().head == p(1, 3))
  doc.replace_range("尾", p(3, 2), to=p(2, 0))
  assert_true(doc.selection().anchor == p(2, 1))
  assert_true(doc.selection().head == p(1, 3))
  doc.set_selection(p(9, 5), head=p(-1, 5))
  assert_true(doc.selection().anchor == p(2, 2))
  assert_true(doc.selection().head == p(0, 0))
  doc.replace_range("", p(9, 0), to=p(-1, 0))
  assert_eq(doc.get_value(), "")
  assert_true(doc.selection().head == p(0, 0))
  assert_true(doc.selection().empty())
}

///|
test "typing, pasting and deleting the current selection leave a single cursor" {
  let doc = @text.Document::new("ab\n\ncd")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  doc.set_selection(p(2, 1), head=p(0, 1))
  assert_eq(doc.get_selection(), "b\n\nc")
  assert_eq(doc.get_selection(line_sep="\r\n"), "b\r\n\r\nc")
  assert_true(doc.selection().anchor == p(2, 1))
  assert_true(doc.selection().head == p(0, 1))
  doc.replace_selection("甲\r\n😀")
  assert_eq(doc.get_value(), "a甲\n😀d")
  assert_true(doc.selection().empty())
  assert_true(doc.selection().head == p(1, 2))
  assert_eq(doc.get_selection(), "")
  doc.replace_selection("!")
  assert_eq(doc.get_value(), "a甲\n😀!d")
  assert_true(doc.selection().empty())
  assert_true(doc.selection().head == p(1, 3))
  doc.set_selection(p(1, 1), head=p(1, 3))
  assert_eq(doc.get_selection(), "😀!")
  doc.replace_selection("")
  assert_eq(doc.get_value(), "a甲\nd")
  assert_true(doc.selection().empty())
  assert_true(doc.selection().head == p(1, 0))
  doc.replace_selection("")
  assert_eq(doc.get_value(), "a甲\nd")
  assert_true(doc.selection().empty())
  assert_true(doc.selection().head == p(1, 0))
}
