///|
test "undo own marker on divergent boundary" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(1, 1),
    p(1, 3),
    options=@core.MarkOptions::new(shared=true),
  )
  parent.replace_range("XY", p(0, 1), to=p(1, 1))
  assert_eq(slice.get_value(), "XYbb")
  let copy = slice.get_all_marks()[0]
  assert_true(copy.find_side(-1) == Some(p(0, 2)))
  parent.replace_range("!", p(0, 0))
  parent.undo()
  assert_eq(copy.find_side(-1).map(x => x.ch), Some(2))
}

///|
test "nested disjoint link regains mark" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let _ = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@core.MarkOptions::new(shared=true, read_only=true),
  )
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let child = slice.linked_doc(shared_hist=true)
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  assert_eq(child.get_value(), "ccc")
  assert_eq(slice.get_all_marks().length(), 1)
  assert_eq(child.get_all_marks().length(), 1)
}

///|
test "reactivated dormant mark clears on enter" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let mark = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@core.MarkOptions::new(shared=true, clear_on_enter=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.get_all_marks().length(), 1)
  slice.set_cursor(p(2, 1))
  assert_true(mark.explicitly_cleared())
}

///|
test "partial line full replace roundtrip" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=0, to=1, shared_hist=true)
  parent.replace_range("X", p(0, 1), to=p(1, 2))
  assert_eq(parent.get_value(), "aXb")
  assert_eq(slice.get_value(), "aX")
  slice.set_value("y")
  slice.undo()
  assert_eq(parent.get_value(), "aXb")
}

///|
test "clipped recipient keeps its own last-line suffix" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let edit = parent.linked_doc(from=0, to=2, shared_hist=true)
  let other = parent.linked_doc(from=1, to=3, shared_hist=true)
  parent.replace_range("X", p(1, 1), to=p(2, 2))
  assert_eq(edit.get_value(), "aaa\nbX")
  assert_eq(other.get_value(), "bXc")
  edit.set_value("N\nM")
  assert_eq(other.get_value(), "Mc")
}

///|
test "project from the history group's root" {
  let p = (l, c) => @core.Pos::new(l, c)
  let root = @core.Doc::new("aaa\nbbb\nccc")
  let parent = root.linked_doc()
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@core.MarkOptions::new(shared=true, read_only=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  assert_eq(slice.get_value(), "ccc")
  slice.replace_range("!", p(2, 1))
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
}

///|
test "independent history preserves shared range on undo" {
  let p = (l, c) => @core.Pos::new(l, c)
  let root = @core.Doc::new("abc")
  let view = root.linked_doc()
  let mark = root.mark_text(
    p(0, 0),
    p(0, 2),
    options=@core.MarkOptions::new(shared=true, read_only=true),
  )
  view.set_value("xyz")
  view.undo()
  assert_eq(view.get_all_marks().length(), 1)
  assert_true(mark.find_range() is Some(_))
  root.replace_range("!", p(0, 1))
  assert_eq(root.get_value(), "abc")
}

///|
test "link joined while mark was hidden" {
  let p = (l, c) => @core.Pos::new(l, c)
  let root = @core.Doc::new("abc")
  let _ = root.mark_text(
    p(0, 0),
    p(0, 2),
    options=@core.MarkOptions::new(shared=true, read_only=true),
  )
  root.set_value("xyz")
  let view = root.linked_doc(shared_hist=true)
  root.undo()
  view.replace_range("!", p(0, 1))
  assert_eq(root.get_value(), "abc")
}

///|
test "coalesced shared insertions retain the full multiline redo payload" {
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("a\nb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  parent.replace_range("x", p(1, 1), origin="+input")
  parent.replace_range("\ny", p(1, 2), origin="+input")
  parent.replace_range("z", p(2, 1), origin="+input")
  assert_eq(parent.history_size().0, 1)
  slice.undo()
  assert_eq(parent.get_value(), "a\nb")
  slice.redo()
  assert_eq(parent.get_value(), "a\nbx\nyz")
}

///|
test "undoing and redoing a shared-history marker leaves its text in place" {
  let doc = @core.Doc::new("text")
  let view = doc.linked_doc(shared_hist=true)
  let p = c => @core.Pos::new(0, c)
  let mark = doc.mark_text(
    p(1),
    p(3),
    options=@core.MarkOptions::new(add_to_history=true),
  )
  view.undo()
  assert_eq(doc.get_value(), "text")
  assert_true(mark.find_range() is None)
  view.redo()
  assert_eq(doc.get_value(), "text")
  assert_true(mark.find_range() is Some(_))
}

///|
test "redo retains text after the original view moves away from its edit" {
  let parent = @core.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  slice.replace_range("X", @core.Pos::new(1, 1))
  parent.set_value("Y\nZ")
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  parent.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  parent.redo()
  assert_eq(parent.get_value(), "aaa\nbXbb\nccc")
}
