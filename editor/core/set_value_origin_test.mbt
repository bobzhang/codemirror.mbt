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
  let slice_marker = slice.mark_text(
    @core.Pos::new(6, 0),
    @core.Pos::new(7, 3),
    options=@core.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  for value in ["X\nY\nZ", "", "abc", "long\nagain"] {
    slice.set_value(value)
    let point = @core.Pos::new(6, 1)
    assert_true(parent.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(slice.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(slice_marker.find_range() is None)
  }
}

///|
test "independent undo keeps the shared marker on a sibling slice" {
  let doc = @core.Doc::new("top\nline\nend")
  let edit = doc.linked_doc(from=1, to=2)
  let sibling = doc.linked_doc(from=1, to=2)
  let p = (line, ch) => @core.Pos::new(line, ch)
  let mark = doc.mark_text(
    p(0, 1),
    p(2, 1),
    options=@core.MarkOptions::new(shared=true),
  )
  edit.set_value("x")
  edit.undo()
  assert_eq(sibling.get_value(), "line")
  assert_true(sibling.find_marks_at(p(1, 2)).any(m => physical_equal(m, mark)))
  edit.redo()
  assert_true(sibling.find_marks_at(p(1, 1)).any(m => physical_equal(m, mark)))
}

///|
test "an inclusive fold start recovers its height on edit and clear" {
  let doc = @core.Doc::new("aaa\nbbb\nccc")
  let p = (line, ch) => @core.Pos::new(line, ch)
  let opts = @core.MarkOptions::new(
    collapsed=true,
    inclusive_left=true,
    inclusive_right=true,
  )
  let _ = doc.mark_text(p(0, 0), p(1, 3), options=opts)
  doc.linked_doc(from=1, to=3).set_value("XX")
  assert_eq(doc.height(), 1.0)
  let one = @core.Doc::new("abc")
  let fold = one.mark_text(p(0, 1), p(0, 3), options=opts)
  one.replace_range("", p(0, 0), to=p(0, 1))
  assert_eq(one.height(), 0.0)
  fold.clear()
  assert_eq(one.height(), 1.0)
}

///|
test "shared marks keep their extent in overlapping and exactly covered slices" {
  let p = (line, ch) => @core.Pos::new(line, ch)
  let parent = @core.Doc::new("top\none\ntwo\nend")
  let a = parent.linked_doc(from=1, to=3)
  let b = parent.linked_doc(from=2, to=4)
  let crossing = parent.mark_text(
    p(0, 1),
    p(3, 1),
    options=@core.MarkOptions::new(shared=true),
  )
  let exact = parent.mark_text(
    p(1, 0),
    p(2, 3),
    options=@core.MarkOptions::new(
      shared=true,
      inclusive_left=true,
      inclusive_right=true,
    ),
  )
  a.set_value("A\nBB")
  for d in [parent, a, b] {
    let marks = d.find_marks_at(p(2, 1))
    assert_true(marks.any(m => physical_equal(m, crossing)))
    assert_true(marks.any(m => physical_equal(m, exact)))
  }
}

///|
test "shared undo clips a saved fold to the line restored in the slice" {
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=3, shared_hist=true)
  let fold = slice.mark_text(
    @core.Pos::new(1, 0),
    @core.Pos::new(2, 1),
    options=@core.MarkOptions::new(inclusive_left=true, collapsed=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  assert_eq(slice.get_value(), "ccc")
  assert_eq(fold.find_side(-1).map(p => (p.line, p.ch)), Some((2, 0)))
  assert_eq(fold.find_side(1).map(p => (p.line, p.ch)), Some((2, 1)))
  parent.redo()
  assert_eq(slice.get_value(), "Y")
}

///|
test "a clipped edit preserves real marker boundaries and bookmark affinity" {
  let p = (line, ch) => @core.Pos::new(line, ch)
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=3)
  let _ = parent.mark_text(
    p(1, 0),
    p(2, 2),
    options=@core.MarkOptions::new(shared=true, inclusive_left=true),
  )
  parent.replace_range("X\nYZ", p(0, 1), to=p(1, 1))
  assert_true(parent.find_marks_at(p(1, 1)).is_empty())
  assert_true(slice.find_marks_at(p(1, 1)).is_empty())
  let other = @core.Doc::new("aaa\nbbb\nccc")
  let middle = other.linked_doc(from=1, to=2)
  let bookmark = other.set_bookmark(p(2, 1), shared=true)
  middle.replace_range("YZ", p(1, 3))
  assert_eq(middle.get_all_marks().length(), 1)
  assert_true(
    physical_equal(middle.get_all_marks()[0].parent().unwrap(), bookmark),
  )
}

///|
test "undo drops a fold with an empty intersection in the restored slice" {
  let parent = @core.Doc::new("aaa\nbbb\nddd\nccc")
  let slice = parent.linked_doc(from=1, to=4, shared_hist=true)
  let fold = slice.mark_text(
    @core.Pos::new(2, 1),
    @core.Pos::new(3, 0),
    options=@core.MarkOptions::new(collapsed=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  assert_true(fold.find_range() is None)
}

///|
test "redo clears an inclusive marker in a fully replaced linked slice" {
  let parent = @core.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let pos = c => @core.Pos::new(1, c)
  let mark = slice.mark_text(
    pos(0),
    pos(3),
    options=@core.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  parent.set_value("X\nYY")
  assert_true(mark.find_range() is None)
  parent.undo()
  assert_true(mark.find_range() is Some(_))
  parent.redo()
  assert_true(mark.find_range() is None)
}

///|
test "clearing the last fold in a chain restores the visible start line" {
  let doc = @core.Doc::new("aaa\nbbb\nccc")
  let p = (line, ch) => @core.Pos::new(line, ch)
  let _ = doc.mark_text(
    p(0, 0),
    p(1, 1),
    options=@core.MarkOptions::new(collapsed=true, inclusive_left=true),
  )
  let last = doc.mark_text(
    p(1, 1),
    p(2, 2),
    options=@core.MarkOptions::new(
      collapsed=true,
      inclusive_left=true,
      inclusive_right=true,
    ),
  )
  assert_eq(doc.height(), 1.0)
  doc.replace_range("", p(2, 2), to=p(2, 3))
  last.clear()
  assert_eq(doc.height(), 2.0)
}

///|
test "redo from the parent repeats the slice's original full replacement" {
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let mark = slice.mark_text(
    @core.Pos::new(1, 0),
    @core.Pos::new(1, 3),
    options=@core.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  slice.set_value("X")
  assert_true(mark.find_range() is None)
  parent.undo()
  assert_true(mark.find_range() is Some(_))
  parent.redo()
  assert_true(mark.find_range() is None)
}

///|
test "undo of set_value retains the current first line handle" {
  let doc = @core.Doc::new("old")
  doc.set_value("new")
  let line = doc.get_line_handle(0).unwrap()
  doc.undo()
  assert_true(physical_equal(line, doc.get_line_handle(0).unwrap()))
  doc.redo()
  assert_true(physical_equal(line, doc.get_line_handle(0).unwrap()))
}

///|
test "undo restores a single fold start when a linked slice grows upwards" {
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let p = (line, ch) => @core.Pos::new(line, ch)
  let fold = slice.mark_text(
    p(1, 0),
    p(1, 3),
    options=@core.MarkOptions::new(
      collapsed=true,
      inclusive_left=true,
      inclusive_right=true,
    ),
  )
  parent.replace_range("", p(0, 0), to=p(1, 1))
  parent.undo()
  assert_eq(slice.get_value(), "aaa\nbbb")
  assert_eq(fold.lines().length(), 1)
  assert_eq(fold.find_side(-1).map(v => (v.line, v.ch)), Some((1, 0)))
  assert_eq(fold.find_side(1).map(v => (v.line, v.ch)), Some((1, 3)))
}
