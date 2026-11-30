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
test "exported history restores vertical goals and cursor affinity on import" {
  let doc = @core.Doc::new("abcdef")
  doc.set_cursor(@core.Pos::new(0, 2, sticky=Before))
  doc.selection().primary().set_goal_column(45)
  doc.replace_range("Q", @core.Pos::new(0, 0))
  let (done, undone) = doc.get_history()
  doc.set_history(done, undone)
  doc.undo()
  assert_eq(doc.selection().primary().goal_column, Some(45))
  assert_eq(doc.get_cursor().sticky, Some(Before))
}

///|
test "copying a document keeps its live cursor and pending history independent" {
  let original = @core.Doc::new("abcdef")
  original.set_cursor(@core.Pos::new(0, 2))
  original.selection().primary().set_goal_column(30)
  let copy = original.copy(copy_history=true)
  copy.selection().primary().set_goal_column(45)
  assert_eq(original.selection().primary().goal_column, Some(30))
  copy.replace_range("Q", @core.Pos::new(0, 0))
  copy.undo()
  assert_eq(copy.selection().primary().goal_column, Some(45))
}

///|
test "the originating document keeps its pending goal after a shared history splits" {
  for child_owns in [false, true] {
    let doc = @core.Doc::new("abcdef")
    let child = doc.linked_doc(shared_hist=true)
    let (owner, other) = if child_owns { (child, doc) } else { (doc, child) }
    owner.set_cursor(@core.Pos::new(0, 2))
    owner.selection().primary().set_goal_column(30)
    doc.unlink_doc(child)
    owner.selection().primary().set_goal_column(45)
    owner.replace_range("Q", @core.Pos::new(0, 0))
    owner.undo()
    assert_eq(owner.selection().primary().goal_column, Some(45))
    let (past, _) = other.get_history()
    guard past.last() is Some(Sel(snapshot)) else {
      fail("missing split selection")
    }
    assert_eq(snapshot.primary().goal_column, Some(30))
  }
}

///|
test "linked edits leave a pending goal live until its owner's next edit or movement" {
  let parent = @core.Doc::new("abc\ndef")
  let child = parent.linked_doc()
  child.set_cursor(@core.Pos::new(0, 2))
  child.selection().primary().set_goal_column(45)
  parent.replace_range("Z", @core.Pos::new(1, 2))
  child.selection().primary().set_goal_column(50)
  child.replace_range("Q", @core.Pos::new(1, 0))
  child.undo()
  assert_eq(child.selection().primary().goal_column, Some(50))
  parent.replace_range("T", @core.Pos::new(1, 0))
  child.selection().primary().set_goal_column(60)
  child.set_cursor(@core.Pos::new(0, 0))
  child.undo_selection()
  assert_eq(child.selection().primary().goal_column, Some(60))
}

///|
test "replacing an owner's shared history keeps the remaining cursor in bounds" {
  let doc = @core.Doc::new("aaa\nbbb\nccc\nddd")
  let owner = doc.linked_doc(shared_hist=true)
  let external = doc.linked_doc()
  owner.set_cursor(@core.Pos::new(3, 1))
  let (done, undone) = owner.get_history()
  owner.set_history(done, undone)
  external.replace_range("", @core.Pos::new(0, 0), to=@core.Pos::new(1, 0))
  doc.replace_range("X", @core.Pos::new(0, 0))
  doc.undo()
  assert_eq((doc.get_cursor().line, doc.get_cursor().ch), (2, 1))
}

///|
test "undo outside a linked view preserves the parent cursor" {
  let doc = @core.Doc::new("first\nsecond\nthird")
  let first_line = doc.linked_doc(to=1, shared_hist=true)
  doc.set_cursor(@core.Pos::new(2, 2))
  doc.replace_range("Q", @core.Pos::new(2, 0))
  first_line.undo()
  doc.replace_range("Z", @core.Pos::new(2, 0))
  doc.undo()
  assert_eq((doc.get_cursor().line, doc.get_cursor().ch), (2, 2))
}

///|
test "selection redo and repeated text redo capture the current goal" {
  let doc = @core.Doc::new("abcdef")
  doc.set_cursor(@core.Pos::new(0, 2))
  doc.set_cursor(@core.Pos::new(0, 4))
  doc.undo_selection()
  doc.redo_selection()
  doc.selection().primary().set_goal_column(15)
  doc.replace_range("Q", @core.Pos::new(0, 0))
  doc.selection().primary().set_goal_column(30)
  doc.undo()
  assert_eq(doc.selection().primary().goal_column, Some(15))
  doc.redo()
  assert_eq(doc.selection().primary().goal_column, Some(30))
  doc.selection().primary().set_goal_column(45)
  doc.undo()
  doc.redo()
  assert_eq(doc.selection().primary().goal_column, Some(45))
}

///|
test "splitting shared history moves all descendants with the owner" {
  let root = @core.Doc::new("abcdef")
  let child = root.linked_doc(shared_hist=true)
  let grandchild = child.linked_doc(shared_hist=true)
  grandchild.set_cursor(@core.Pos::new(0, 2))
  grandchild.selection().primary().set_goal_column(30)
  root.unlink_doc(child)
  grandchild.selection().primary().set_goal_column(45)
  child.replace_range("Q", @core.Pos::new(0, 0))
  grandchild.undo()
  assert_eq(grandchild.get_value(), "abcdef")
  assert_eq(grandchild.selection().primary().goal_column, Some(45))
  assert_eq(root.get_value(), "abcdef")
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
test "same-coordinate cursor movement in a second document records its live selection" {
  let root = @core.Doc::new("abcd")
  let other = root.linked_doc(shared_hist=true)
  let pos = @core.Pos::new(0, 2)
  other.set_cursor(pos)
  root.set_cursor(pos)
  root.selection().primary().set_goal_column(45)
  root.replace_range("X", @core.Pos::new(0, 0))
  root.undo()
  assert_eq(root.selection().primary().goal_column, Some(45))
}

///|
test "selection undo and redo follow changes in the remembered column in both directions" {
  let doc = @core.Doc::new("abcdef")
  for i in [1, 2, 3] {
    doc.set_cursor(@core.Pos::new(0, i))
    doc.selection().primary().set_goal_column(i.to_double())
  }
  doc.undo_selection()
  assert_eq(doc.get_cursor().ch, 2)
  doc.selection().primary().set_goal_column(45)
  doc.undo_selection()
  assert_eq(doc.get_cursor().ch, 1)
  doc.redo_selection()
  assert_eq(
    (doc.get_cursor().ch, doc.selection().primary().goal_column),
    (2, Some(45)),
  )
  doc.selection().primary().set_goal_column(55)
  doc.redo_selection()
  assert_eq(doc.get_cursor().ch, 3)
  doc.undo_selection()
  assert_eq(
    (doc.get_cursor().ch, doc.selection().primary().goal_column),
    (2, Some(55)),
  )
}

///|
test "splitting a history preserves saved generations across undo and divergent edits" {
  let root = @core.Doc::new("abcdef")
  let child = root.linked_doc(shared_hist=true)
  let grandchild = child.linked_doc(shared_hist=true)
  let pos = @core.Pos::new(0, 0)
  grandchild.replace_range("X", pos)
  let saved = grandchild.change_generation()
  grandchild.replace_range("Y", pos)
  let later = grandchild.change_generation()
  grandchild.undo()
  root.unlink_doc(child)
  for doc in [root, child, grandchild] {
    assert_false(doc.is_clean())
    assert_true(doc.is_clean(gen=saved))
    assert_false(doc.is_clean(gen=later))
  }
  grandchild.replace_range("Z", pos)
  assert_false(grandchild.is_clean(gen=later))
  assert_true(root.is_clean(gen=saved))
}

///|
test "text redo keeps the outgoing live column between consecutive changes" {
  let doc = @core.Doc::new("abcdef")
  let start = @core.Pos::new(0, 0)
  doc.set_cursor(@core.Pos::new(0, 2))
  doc.replace_range("X", start)
  doc.selection().primary().set_goal_column(15)
  doc.replace_range("Y", start)
  doc.undo()
  doc.undo()
  doc.redo()
  assert_eq(doc.selection().primary().goal_column, Some(15))
  doc.selection().primary().set_goal_column(45)
  doc.redo()
  doc.undo()
  assert_eq(doc.selection().primary().goal_column, Some(45))
}

///|
test "a redo cursor survives history import and detaches with its owning document" {
  let parent = @core.Doc::new("abcdef")
  let doc = parent.linked_doc(shared_hist=true)
  let pos = @core.Pos::new(0, 0)
  doc.replace_range("X", pos)
  doc.selection().primary().set_goal_column(15)
  doc.replace_range("Y", pos)
  doc.undo()
  doc.undo()
  doc.redo()
  parent.unlink_doc(doc)
  let (done, undone) = doc.get_history()
  doc.set_history(done, undone)
  doc.selection().primary().set_goal_column(35)
  doc.redo()
  doc.undo()
  assert_eq(doc.selection().primary().goal_column, Some(35))
  let (_, other_redo) = parent.get_history()
  guard other_redo.last() is Some(Sel(saved)) else {
    fail("missing redo selection")
  }
  assert_eq(saved.primary().goal_column, Some(15))
}

///|
test "every direction change in selection and text history retains the last live goal" {
  for text_history in [false, true] {
    for path in 0..<64 {
      let doc = @core.Doc::new("abcdef")
      let goals = [0.0, 1.0, 2.0, 3.0]
      for i in 0..<4 {
        if text_history && i > 0 {
          doc.replace_range("X", @core.Pos::new(0, 0))
        } else {
          doc.set_cursor(@core.Pos::new(0, i))
        }
        doc.selection().primary().set_goal_column(goals[i])
      }
      let mut index = 3
      for step in 0..<6 {
        let forward = ((path >> step) & 1) == 1
        if text_history {
          if forward {
            doc.redo()
          } else {
            doc.undo()
          }
        } else if forward {
          doc.redo_selection()
        } else {
          doc.undo_selection()
        }
        index = if forward { (index + 1).min(3) } else { (index - 1).max(0) }
        assert_eq(
          (
            text_history,
            path,
            step,
            doc.get_cursor().ch,
            doc.selection().primary().goal_column,
          ),
          (text_history, path, step, index, Some(goals[index])),
        )
        goals[index] = (10 + step).to_double()
        doc.selection().primary().set_goal_column(goals[index])
      }
    }
  }
}

///|
test "undo outside a linked view keeps the saved cursor attached to its owner" {
  for split_first in [false, true] {
    let root = @core.Doc::new("first\nsecond")
    let owner = root.linked_doc(shared_hist=true)
    let view = owner.linked_doc(to=1, shared_hist=true)
    let pos = @core.Pos::new(1, 2)
    root.set_cursor(pos)
    owner.set_cursor(pos)
    owner.selection().primary().set_goal_column(15)
    let edit = @core.Pos::new(1, 4)
    owner.replace_range("X", edit)
    if split_first {
      root.unlink_doc(owner)
    }
    view.undo()
    assert_eq(owner.get_value(), "first\nsecond")
    owner.selection().primary().set_goal_column(45)
    owner.replace_range("Y", edit)
    owner.undo()
    assert_eq(
      (owner.get_cursor().ch, owner.selection().primary().goal_column),
      (2, Some(45)),
    )
    assert_eq(root.selection().primary().goal_column, None)
  }
}

///|
test "exporting or importing undo text keeps its lines independent" {
  let original = @core.Doc::new("abc")
  original.replace_range("x", @core.Pos::new(0, 0), to=@core.Pos::new(0, 1))
  let (done, undone) = original.get_history()
  let imported = @core.Doc::new("xbc")
  imported.set_history(done, undone)
  for event in done {
    if event is Changes(change) {
      change.changes[0].text[0] = "corrupt"
    }
  }
  for doc in [original, imported] {
    doc.undo()
    assert_eq(doc.get_value(), "abc")
  }
}

///|
test "redo from the other linked document retains the recorded cursor owner" {
  let a = @core.Doc::new("abcdef")
  let b = a.linked_doc(shared_hist=true)
  for doc in [b, a] {
    doc.set_cursor(@core.Pos::new(0, 2))
  }
  b.selection().primary().set_goal_column(30)
  a.selection().primary().set_goal_column(45)
  a.replace_range("X", @core.Pos::new(0, 0))
  a.undo()
  assert_eq(a.selection().primary().goal_column, Some(45))
  b.selection().primary().set_goal_column(30)
  b.redo()
  a.undo()
  assert_eq(a.selection().primary().goal_column, Some(45))
}

///|
test "undo outside the view restores the owner's goal when the cursor moves" {
  let parent = @core.Doc::new("long\nx\nlong")
  let view = parent.linked_doc(to=1, shared_hist=true)
  parent.set_cursor(@core.Pos::new(1, 1))
  parent.selection().primary().set_goal_column(45)
  parent.replace_range("q", @core.Pos::new(1, 0))
  view.undo()
  let (done, _) = parent.get_history()
  guard done.last() is Some(Sel(saved)) else { fail("missing selection") }
  assert_eq(saved.primary().goal_column, Some(45))
  assert_eq(parent.selection().primary().goal_column, Some(45))
}

///|
test "undo and redo after the selection retain its identity" {
  let doc = @core.Doc::new("cat catalog cat")
  doc.set_selection(@core.Pos::new(0, 0), head=@core.Pos::new(0, 3))
  let selection = doc.selection()
  doc.replace_range("x", @core.Pos::new(0, 15))
  assert_true(physical_equal(doc.selection(), selection))
  doc.undo()
  assert_true(physical_equal(doc.selection(), selection))
  doc.redo()
  assert_true(physical_equal(doc.selection(), selection))
}

///|
test "undo visible edit from a linked view with the primary cursor outside" {
  let parent = @core.Doc::new("first\nsecond")
  let child = parent.linked_doc(to=1, shared_hist=true)
  parent.set_cursor(@core.Pos::new(1, 2))
  parent.replace_range("X", @core.Pos::new(0, 1))
  child.undo()
  assert_eq(parent.get_value(), "first\nsecond")
  assert_eq(child.get_cursor().line, 0)
}

///|
test "either linked document can undo or redo the recorded cursor" {
  for path in 0..<256 {
    let owner = @core.Doc::new("abcdef")
    let other = owner.linked_doc(shared_hist=true)
    let at = @core.Pos::new(0, 1)
    other.set_cursor(at)
    owner.set_cursor(at)
    for stage in 0..<4 {
      if stage > 0 {
        owner.replace_range("X", @core.Pos::new(0, 0))
      }
      owner.selection().primary().set_goal_column((30 + stage).to_double())
    }
    let mut stage = 3
    for step in 0..<4 {
      let action = (path >> (2 * step)) & 3
      let doc = if action < 2 { owner } else { other }
      let forward = (action & 1) == 1
      if (forward && stage == 3) || (!forward && stage == 0) {
        continue
      }
      if forward {
        doc.redo()
        stage += 1
      } else {
        doc.undo()
        stage -= 1
      }
      assert_eq(
        (path, step, doc.get_cursor().ch, doc.selection().primary().goal_column),
        (path, step, stage + 1, Some((30 + stage).to_double())),
      )
    }
  }
}
