///|
fn selection_snapshot(
  doc : @core.Doc,
) -> (Int32, Array[(Int32, Int32, Int32, Int32)]) {
  let sel = doc.selection()
  (
    sel.prim_index(),
    sel.ranges().map(r => (r.anchor.line, r.anchor.ch, r.head.line, r.head.ch)),
  )
}

///|
test "cross-line replacement maps multiple selections and undo restores their direction" {
  let original = "a😀bc\nsecond\n尾😀end\nlast"
  let doc = @core.Doc::new(original, first_line=10)
  fn range(line : Int32, anchor : Int32, head : Int32) -> @core.Range {
    @core.Range::new(@core.Pos::new(line, anchor), @core.Pos::new(line, head))
  }
  doc.set_selections(
    [range(13, 2, 1), range(10, 1, 0), range(11, 2, 4), range(12, 6, 5)],
    primary=0,
  )
  let before = (
    3,
    [(10, 1, 10, 0), (11, 2, 11, 4), (12, 6, 12, 5), (13, 2, 13, 1)],
  )
  let after = (
    3,
    [(10, 1, 10, 0), (11, 2, 11, 2), (11, 5, 11, 4), (12, 2, 12, 1)],
  )
  assert_eq(selection_snapshot(doc), before)
  doc.replace_range(
    "甲\n😀",
    @core.Pos::new(10, 3),
    to=@core.Pos::new(12, 3),
  )
  assert_eq(doc.get_value(), "a😀甲\n😀end\nlast")
  assert_eq(selection_snapshot(doc), after)
  doc.undo()
  assert_eq(doc.get_value(), original)
  assert_eq(selection_snapshot(doc), before)
  doc.redo()
  assert_eq(selection_snapshot(doc), after)
}

///|
test "undo in a linked document restores the saved multi-selection after two external edits" {
  let doc = @core.Doc::new("aa\nbb\ncc\ndd")
  let linked = doc.linked_doc()
  linked.set_selections(
    [
      @core.Range::new(@core.Pos::new(2, 1), @core.Pos::new(2, 0)),
      @core.Range::new(@core.Pos::new(3, 2), @core.Pos::new(3, 2)),
    ],
    primary=0,
  )
  linked.replace_range("X", @core.Pos::new(3, 1))
  doc.replace_range("prefix\n", @core.Pos::new(0, 0))
  let (done, _) = linked.get_history()
  guard done.last() is Some(Sel(saved)) else { fail("missing saved selection") }
  let head = saved.primary().head
  assert_eq((head.line, head.ch), (3, 0))
  doc.replace_range("one more\n", @core.Pos::new(0, 0))
  assert_true(physical_equal(saved.primary().head, head))
  assert_eq((head.line, head.ch), (3, 0))
  linked.undo()
  assert_eq(linked.get_value(), "one more\nprefix\naa\nbb\ncc\ndd")
  assert_eq(selection_snapshot(linked), (0, [(4, 1, 4, 0), (5, 2, 5, 2)]))
}

///|
test "empty change-object text retains the supplied end position" {
  let from = @core.Pos::new(1, 2)
  let to = @core.Pos::new(4, 3, sticky=After)
  assert_true(
    physical_equal(@core.change_end(@core.ChangeObj::new(from, to, [])), to),
  )
}

///|
test "a detached slice clips the saved parent cursor on undo and redo" {
  let p = (line, column) => @core.Pos::new(line, column)
  let root = @core.Doc::new("a\nb")
  let slice = root.linked_doc(from=1, shared_hist=true)
  root.replace_range("!", p(1, 1))
  root.unlink_doc(slice)
  slice.undo()
  assert_eq(slice.get_value(), "b")
  assert_true(slice.get_cursor() == p(1, 0))
  slice.redo()
  assert_eq(slice.get_value(), "b!")
  assert_true(slice.get_cursor() == p(1, 0))
  assert_eq(root.get_value(), "a\nb!")
}

///|
test "selection undo skips parent cursors that clip to the current cursor" {
  let p = (l, c) => @core.Pos::new(l, c)
  let root = @core.Doc::new("aa\nbb\ncc")
  let slice = root.linked_doc(from=1, to=2, shared_hist=true)
  slice.set_cursor(p(1, 1))
  slice.set_cursor(p(1, 0))
  root.set_cursor(p(0, 1))
  slice.undo_selection()
  assert_true(slice.get_cursor() == p(1, 1))
}

///|
test "selection undo restores a cursor in text restored by the same undo" {
  let root = @core.Doc::new("abc")
  let _ = root.linked_doc()
  root.set_cursor(@core.Pos::new(0, 3))
  root.clear_history()
  root.replace_range("", @core.Pos::new(0, 0), to=@core.Pos::new(0, 3))
  root.undo_selection()
  assert_eq(root.get_value(), "abc")
  assert_true(root.get_cursor() == @core.Pos::new(0, 3))
}
