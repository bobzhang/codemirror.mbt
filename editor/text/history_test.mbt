///|
test "undo and redo restore the selection saved at each edit" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let doc = @text.Document::new("a😀\n\n尾z")
  doc.set_selection(p(2, 1), head=p(0, 1))
  let before = doc.selection()
  before.set_goal_column(8)
  doc.replace_selection("X\r\n🍐")
  let after = doc.selection()
  assert_eq(doc.get_value(), "aX\n🍐z")
  assert_true(after.empty() && after.head == p(1, 2))
  before.set_goal_column(99)
  after.set_goal_column(42)
  doc.set_selection(p(0, 0))
  doc.undo()
  assert_eq(doc.get_value(), "a😀\n\n尾z")
  assert_eq(doc.get_selection(), "😀\n\n尾")
  assert_true(doc.selection().anchor == p(2, 1))
  assert_true(doc.selection().head == p(0, 1))
  assert_eq(doc.selection().goal_column, Some(8.0))
  doc.selection().set_goal_column(10)
  doc.redo()
  assert_eq(doc.get_value(), "aX\n🍐z")
  assert_true(doc.selection().empty() && doc.selection().head == p(1, 2))
  assert_eq(doc.selection().goal_column, None)
  doc.undo()
  assert_eq(doc.selection().goal_column, Some(8.0))
}

///|
test "moving the cursor and an empty edit preserve redo while a new edit branches" {
  let p = ch => @selection.Pos::new(0, ch)
  let make_doc : (String) -> @text.Document = @text.Document::new
  let doc = make_doc("")
  doc.replace_selection("a")
  doc.replace_selection("b")
  doc.undo()
  assert_eq(doc.get_value(), "a")
  doc.set_selection(p(0))
  doc.replace_selection("")
  doc.redo()
  assert_eq(doc.get_value(), "ab")
  assert_true(doc.selection().head == p(2))
  doc.undo()
  doc.set_selection(p(0))
  doc.replace_selection("c")
  doc.redo()
  assert_eq(doc.get_value(), "ca")
  assert_true(doc.selection().head == p(1))
  doc.undo()
  assert_eq(doc.get_value(), "a")
  assert_true(doc.selection().head == p(0))
  doc.undo()
  assert_eq(doc.get_value(), "")
  doc.undo()
  assert_eq(doc.get_value(), "")
  doc.redo()
  doc.redo()
  assert_eq(doc.get_value(), "ca")
}

///|
test "the undo depth bounds retained edits and can disable recording" {
  let doc = @text.Document::with_undo_depth("", 2)
  for text in ["a", "b", "c", "d"] {
    doc.replace_selection(text)
  }
  doc.undo()
  doc.undo()
  doc.undo()
  assert_eq(doc.get_value(), "ab")
  doc.redo()
  doc.replace_selection("!")
  doc.redo()
  assert_eq(doc.get_value(), "abc!")
  doc.undo()
  doc.undo()
  assert_eq(doc.get_value(), "ab")
  for depth in [0, -1] {
    let doc = @text.Document::with_undo_depth("x", depth)
    doc.replace_selection("😀")
    doc.undo()
    doc.redo()
    assert_eq(doc.get_value(), "😀x")
    assert_eq(doc.selection().head.ch, 2)
  }
}

///|
test "history preserves a leading byte order mark, NUL and a final empty line" {
  let original = "\uFEFFold\u0000\n"
  let replacement = "\uFEFF😀\u0000\r\n"
  let doc = @text.Document::new(original)
  doc.set_selection(@selection.Pos::new(0, 0), head=@selection.Pos::new(1, 0))
  doc.replace_selection(replacement)
  doc.undo()
  assert_eq(doc.get_value(), original)
  doc.redo()
  assert_eq(doc.get_value(), "\uFEFF😀\u0000\n")
}
