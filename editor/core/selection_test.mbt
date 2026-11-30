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
  let (snapshot, _) = linked.get_history()
  fn saved_heads() -> Array[(Int32, Int32)] {
    snapshot.filter_map(event => {
      match event {
        Sel(selection) => {
          let head = selection.primary().head
          Some((head.line, head.ch))
        }
        Changes(_) => None
      }
    })
  }
  let before = saved_heads()
  assert_true(!before.is_empty())
  doc.replace_range("one more\n", @core.Pos::new(0, 0))
  assert_eq(saved_heads(), before)
  let (exported, _) = linked.get_history()
  for event in exported {
    if event is Sel(selection) {
      selection.primary().set_goal_column(12345)
      let beyond_end = @core.Pos::new(100, 0)
      selection.ranges[selection.prim_index] = @core.Range::new(
        beyond_end, beyond_end,
      )
    }
  }
  let (live, _) = linked.get_history()
  for event in live {
    if event is Sel(selection) {
      assert_true(selection.primary().goal_column != Some(12345))
    }
  }
  linked.undo()
  assert_eq(linked.get_value(), "one more\nprefix\naa\nbb\ncc\ndd")
  assert_eq(selection_snapshot(linked), (0, [(4, 1, 4, 0), (5, 2, 5, 2)]))
}

///|
test "mutating a retained selection array cannot change linked undo or redo" {
  let parent = @core.Doc::new("abcdef\n123\nxyz")
  let child = parent.linked_doc()
  child.set_cursor(@core.Pos::new(0, 2))
  let previous = child.list_selections()
  child.replace_range("Q", @core.Pos::new(0, 0))
  let current = child.list_selections()
  parent.replace_range("Z", @core.Pos::new(2, 2))
  let other = @core.Pos::new(0, 5)
  previous[0] = @core.Range::new(other, other)
  child.undo()
  assert_eq(child.get_cursor().ch, 2)
  current[0] = @core.Range::new(other, other)
  child.redo()
  assert_eq(child.get_cursor().ch, 3)
}

///|
test "undo restores a vertical goal set on the live range before editing" {
  let doc = @core.Doc::new("abcdef")
  doc.set_cursor(@core.Pos::new(0, 2))
  doc.selection().primary().set_goal_column(45)
  doc.replace_range("Q", @core.Pos::new(0, 0))
  assert_eq(doc.selection().primary().goal_column, None)
  doc.selection().primary().set_goal_column(60)
  doc.undo()
  assert_eq(doc.get_cursor().ch, 2)
  assert_eq(doc.selection().primary().goal_column, Some(45))
  doc.redo()
  assert_eq(doc.get_cursor().ch, 3)
  assert_eq(doc.selection().primary().goal_column, Some(60))
}

///|
test "undo and redo restore different vertical goals at the same cursor" {
  let doc = @core.Doc::new("abcdef")
  doc.set_cursor(@core.Pos::new(0, 2))
  doc.selection().primary().set_goal_column(45)
  doc.replace_range("Q", @core.Pos::new(0, 6))
  doc.selection().primary().set_goal_column(60)
  doc.undo()
  assert_eq(doc.get_cursor().ch, 2)
  assert_eq(doc.selection().primary().goal_column, Some(45))
  doc.redo()
  assert_eq(doc.selection().primary().goal_column, Some(60))
}

///|
test "selection-only undo restores the outgoing goal" {
  let doc = @core.Doc::new("abcdef")
  doc.set_cursor(@core.Pos::new(0, 2))
  doc.selection().primary().set_goal_column(45)
  doc.set_cursor(@core.Pos::new(0, 4))
  doc.undo_selection()
  assert_eq(doc.get_cursor().ch, 2)
  assert_eq(doc.selection().primary().goal_column, Some(45))
}

///|
test "shared history captures the originating document's goal at equal coordinates" {
  let doc = @core.Doc::new("abcdef\nx\nabcdef")
  let child = doc.linked_doc(shared_hist=true)
  child.set_cursor(@core.Pos::new(1, 1))
  doc.set_cursor(@core.Pos::new(0, 0))
  let pos = @core.Pos::new(1, 1)
  let range = @core.Range::new(pos, pos)
  range.set_goal_column(45)
  @core.set_selection(doc, @core.Selection::new([range], 0))
  assert_eq(child.selection().primary().goal_column, None)
  child.replace_range("\n", @core.Pos::new(0, 0))
  doc.undo()
  assert_eq(doc.get_cursor().line, 1)
  assert_eq(doc.selection().primary().goal_column, Some(45))
}

///|
test "empty change-object text retains the supplied end position" {
  let from = @core.Pos::new(1, 2)
  let to = @core.Pos::new(4, 3, sticky=After)
  assert_true(
    physical_equal(@core.change_end(@core.ChangeObj::new(from, to, [])), to),
  )
}
