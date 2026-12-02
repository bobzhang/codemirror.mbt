///|
fn selection_snapshot(
  doc : @model.Doc,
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
  let doc = @model.Doc::new(original, first_line=10)
  fn range(line : Int32, anchor : Int32, head : Int32) -> @selection.Range {
    @selection.Range::new(
      @selection.Pos::new(line, anchor),
      @selection.Pos::new(line, head),
    )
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
    @selection.Pos::new(10, 3),
    to=@selection.Pos::new(12, 3),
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
  let doc = @model.Doc::new("aa\nbb\ncc\ndd")
  let linked = doc.linked_doc()
  linked.set_selections(
    [
      @selection.Range::new(
        @selection.Pos::new(2, 1),
        @selection.Pos::new(2, 0),
      ),
      @selection.Range::new(
        @selection.Pos::new(3, 2),
        @selection.Pos::new(3, 2),
      ),
    ],
    primary=0,
  )
  linked.replace_range("X", @selection.Pos::new(3, 1))
  doc.replace_range("prefix\n", @selection.Pos::new(0, 0))
  let (done, _) = linked.get_history()
  guard done.last() is Some(Sel(saved)) else { fail("missing saved selection") }
  let head = saved.primary().head
  assert_eq((head.line, head.ch), (3, 0))
  doc.replace_range("one more\n", @selection.Pos::new(0, 0))
  assert_true(physical_equal(saved.primary().head, head))
  assert_eq((head.line, head.ch), (3, 0))
  linked.undo()
  assert_eq(linked.get_value(), "one more\nprefix\naa\nbb\ncc\ndd")
  assert_eq(selection_snapshot(linked), (0, [(4, 1, 4, 0), (5, 2, 5, 2)]))
}

///|
test "empty change-object text retains the supplied end position" {
  let from = @selection.Pos::new(1, 2)
  let to = @selection.Pos::new(4, 3, sticky=After)
  assert_true(
    physical_equal(@model.change_end(@model.ChangeObj::new(from, to, [])), to),
  )
}

///|
test "a detached slice clips the saved parent cursor on undo and redo" {
  let p = (line, column) => @selection.Pos::new(line, column)
  let root = @model.Doc::new("a\nb")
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
test "independent history clips a missing last line to the UTF-16 end restored by undo" {
  let p = (line, column) => @selection.Pos::new(line, column)
  let root = @model.Doc::new("before\nz😀\nafter", first_line=-1)
  let slice = root.linked_doc(from=0, to=1, shared_hist=true)
  root.set_cursor(p(1, 1))
  root.clear_history()
  root.replace_range("", p(0, 1), to=p(0, 3))
  root.unlink_doc(slice)
  let peer = slice.linked_doc()
  slice.undo()
  assert_eq(peer.get_value(), "z😀")
  assert_true(slice.get_cursor() == p(0, 3))
  slice.redo()
  assert_eq(peer.get_value(), "z")
  assert_true(slice.get_cursor() == p(0, 1))
  assert_eq(root.get_value(), "before\nz\nafter")
}

///|
test "clipping a parent selection coalesces duplicate cursors and keeps the backward primary" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb\nccc")
  let slice = root.linked_doc(from=1, to=2, shared_hist=true)
  root.set_selections(
    [
      @selection.Range::new(p(0, 0), p(0, 0)),
      @selection.Range::new(p(0, 2), p(0, 2)),
      @selection.Range::new(p(1, 3), p(1, 1)),
    ],
    primary=2,
  )
  root.clear_history()
  root.replace_range("!", p(1, 3))
  root.unlink_doc(slice)
  slice.undo()
  assert_eq(slice.get_value(), "bbb")
  assert_eq(selection_snapshot(slice), (1, [(1, 0, 1, 0), (1, 3, 1, 1)]))
  slice.redo()
  assert_eq(slice.get_value(), "bbb!")
  assert_eq(selection_snapshot(slice), (1, [(1, 0, 1, 0), (1, 4, 1, 1)]))
}

///|
test "an active shared history retains the parent's original column across a slice with an atomic marker" {
  let p = (line, column) => @selection.Pos::new(line, column)
  let root = @model.Doc::new("prefix\nabc\ndef")
  let slice = root.linked_doc(from=1, shared_hist=true)
  root.replace_range("", p(0, 6), to=p(1, 0))
  assert_eq(slice.get_value(), "abc\ndef")
  ignore(
    slice.mark_text(
      p(0, 1),
      p(0, 3),
      options=@model.MarkOptions::new(is_atomic=true, inclusive_right=true),
    ),
  )
  root.set_cursor(p(0, 7))
  root.clear_history()
  root.replace_range("!", p(1, 3))
  slice.undo()
  slice.redo()
  root.undo()
  assert_eq(root.get_value(), "prefixabc\ndef")
  assert_true(root.get_cursor() == p(0, 7))
}
