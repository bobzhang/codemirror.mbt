///|
test "set_value replaces exactly the document at its own line origin" {
  for first in [-4, 0, 7] {
    let doc = @core.Doc::new("one\ntwo", first_line=first)
    doc.set_value("甲😀\n\nend")
    assert_eq(doc.get_value_lines(), ["甲😀", "", "end"])
    assert_eq((doc.first_line(), doc.last_line()), (first, first + 2))
    doc.set_value("")
    assert_eq(doc.get_value_lines(), [""])
    assert_eq((doc.first_line(), doc.last_line()), (first, first))
    doc.undo()
    assert_eq(doc.get_value_lines(), ["甲😀", "", "end"])
    doc.redo()
    assert_eq(doc.get_value_lines(), [""])
  }
}

///|
test "set_value in a linked slice preserves the parent's surrounding lines" {
  for shared_hist in [false, true] {
    let parent = @core.Doc::new("top\none\ntwo\nbottom", first_line=5)
    let slice = parent.linked_doc(from=6, to=8, shared_hist~)
    let top = parent.get_line_handle(5).unwrap()
    let bottom = parent.get_line_handle(8).unwrap()
    slice.set_value("甲\n\n😀")
    assert_eq(slice.get_value_lines(), ["甲", "", "😀"])
    assert_eq(parent.get_value_lines(), ["top", "甲", "", "😀", "bottom"])
    assert_true(physical_equal(parent.get_line_handle(5).unwrap(), top))
    assert_true(physical_equal(parent.get_line_handle(9).unwrap(), bottom))
    let history = if shared_hist { parent } else { slice }
    history.undo()
    assert_eq(parent.get_value_lines(), ["top", "one", "two", "bottom"])
    history.redo()
    assert_eq(parent.get_value_lines(), ["top", "甲", "", "😀", "bottom"])
  }
}

///|
test "a parent fold crossing a linked set_value retains both endpoints" {
  for
    (start, end, expected_start, expected_end) in [
      ((5, 1), (6, 2), (5, 1), (6, 0)),
      ((7, 1), (8, 2), (7, 1), (8, 2)),
      ((5, 1), (8, 2), (5, 1), (8, 2)),
    ] {
    let parent = @core.Doc::new("top\none\ntwo\nbottom", first_line=5)
    let slice = parent.linked_doc(from=6, to=8, shared_hist=true)
    let pos = (p : (Int32, Int32)) => @core.Pos::new(p.0, p.1)
    let marker = parent.mark_text(
      pos(start),
      pos(end),
      options=@core.MarkOptions::new(collapsed=true),
    )
    let height = parent.height()
    slice.set_value("A\nB")
    if start.0 == 5 && end.0 == 8 {
      assert_eq(parent.height(), height)
    }
    assert_eq(
      marker.find_side(-1).map(p => (p.line(), p.ch())),
      Some(expected_start),
    )
    assert_eq(
      marker.find_side(1).map(p => (p.line(), p.ch())),
      Some(expected_end),
    )
    assert_true(
      physical_equal(
        @core.visual_line_end(parent.get_line_handle(expected_start.0).unwrap()),
        parent.get_line_handle(expected_end.0).unwrap(),
      ),
    )
    parent.undo()
    assert_eq(marker.find_side(-1).map(p => (p.line(), p.ch())), Some(start))
    assert_eq(marker.find_side(1).map(p => (p.line(), p.ch())), Some(end))
  }
}

///|
test "overlapping linked slices clip the replacement and fold together" {
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let left = parent.linked_doc(from=0, to=2)
  let right = parent.linked_doc(from=1, to=3)
  let fold = right.mark_text(
    @core.Pos::new(1, 1),
    @core.Pos::new(2, 2),
    options=@core.MarkOptions::new(collapsed=true),
  )
  left.set_value("X\nY")
  assert_eq(right.get_value(), "Y\nccc")
  assert_eq(fold.find_side(-1).map(p => (p.line, p.ch)), Some((1, 1)))
  assert_eq(fold.find_side(1).map(p => (p.line, p.ch)), Some((2, 2)))
  assert_true(
    physical_equal(
      @core.visual_line(right.get_line_handle(2).unwrap()),
      right.get_line_handle(1).unwrap(),
    ),
  )
}

///|
test "a shared parent marker remains visible across a replaced slice" {
  let parent = @core.Doc::new("top\none\ntwo\nbottom", first_line=5)
  let slice = parent.linked_doc(from=6, to=8, shared_hist=true)
  let shared = parent.mark_text(
    @core.Pos::new(5, 1),
    @core.Pos::new(8, 1),
    options=@core.MarkOptions::new(shared=true),
  )
  let local = slice.mark_text(
    @core.Pos::new(6, 0),
    @core.Pos::new(7, 3),
    options=@core.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  for value in ["X\nY\nZ", "abc", "long\nagain"] {
    slice.set_value(value)
    let point = @core.Pos::new(6, 1)
    assert_true(parent.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(slice.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(local.find_range() is None)
  }
}
