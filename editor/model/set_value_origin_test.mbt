// Linked-document regression cases harvested from draft PR #160
// (https://github.com/bobzhang/codemirror.mbt/pull/160). Cases marked
// "Expects draft #160" assert #160's behaviour, which has not been compared
// with upstream CodeMirror 5 yet. Cases marked "Port differs from upstream"
// assert upstream's behaviour, checked by running its src/model/Doc.js in
// Node, and fail on main.

///|
test "set_value replaces a document starting at line 0" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  check_set_value_at_origin(0)
}

///|
#skip("Expects draft #160 behaviour: upstream CodeMirror 5 throws in setValue when the document's first line is not 0")
test "set_value replaces exactly the document at a nonzero line origin" {
  for first in [-4, 7] {
    check_set_value_at_origin(first)
  }
}

///|
fn check_set_value_at_origin(first : Int32) -> Unit raise {
  let doc = @model.Doc::new("one\ntwo", first_line=first)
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

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "set_value in a linked slice preserves the parent's surrounding lines" {
  for shared_hist in [false, true] {
    let parent = @model.Doc::new("top\none\ntwo\nbottom", first_line=5)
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
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a parent fold crossing a linked set_value retains both endpoints" {
  for
    (start, end, expected_start, expected_end) in [
      ((5, 1), (6, 2), (5, 1), (6, 0)),
      ((7, 1), (8, 2), (7, 1), (8, 2)),
      ((5, 1), (8, 2), (5, 1), (8, 2)),
    ] {
    let parent = @model.Doc::new("top\none\ntwo\nbottom", first_line=5)
    let slice = parent.linked_doc(from=6, to=8, shared_hist=true)
    let pos = (p : (Int32, Int32)) => @selection.Pos::new(p.0, p.1)
    let marker = parent.mark_text(
      pos(start),
      pos(end),
      options=@model.MarkOptions::new(collapsed=true),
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
        @model.visual_line_end(
          parent.get_line_handle(expected_start.0).unwrap(),
        ),
        parent.get_line_handle(expected_end.0).unwrap(),
      ),
    )
    parent.undo()
    assert_eq(marker.find_side(-1).map(p => (p.line(), p.ch())), Some(start))
    assert_eq(marker.find_side(1).map(p => (p.line(), p.ch())), Some(end))
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "overlapping linked slices clip the replacement and fold together" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let left = parent.linked_doc(from=0, to=2)
  let right = parent.linked_doc(from=1, to=3)
  let fold = right.mark_text(
    @selection.Pos::new(1, 1),
    @selection.Pos::new(2, 2),
    options=@model.MarkOptions::new(collapsed=true),
  )
  left.set_value("X\nY")
  assert_eq(right.get_value(), "Y\nccc")
  assert_eq(fold.find_side(-1).map(p => (p.line, p.ch)), Some((1, 1)))
  assert_eq(fold.find_side(1).map(p => (p.line, p.ch)), Some((2, 2)))
  assert_true(
    physical_equal(
      @model.visual_line(right.get_line_handle(2).unwrap()),
      right.get_line_handle(1).unwrap(),
    ),
  )
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a shared parent marker remains visible across a replaced slice" {
  let parent = @model.Doc::new("top\none\ntwo\nbottom", first_line=5)
  let slice = parent.linked_doc(from=6, to=8, shared_hist=true)
  let shared = parent.mark_text(
    @selection.Pos::new(5, 1),
    @selection.Pos::new(8, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  let slice_marker = slice.mark_text(
    @selection.Pos::new(6, 0),
    @selection.Pos::new(7, 3),
    options=@model.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  for value in ["X\nY\nZ", "", "abc", "long\nagain"] {
    slice.set_value(value)
    let point = @selection.Pos::new(6, 1)
    assert_true(parent.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(slice.find_marks_at(point).any(m => physical_equal(m, shared)))
    assert_true(slice_marker.find_range() is None)
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "independent undo keeps the shared marker on a sibling slice" {
  let doc = @model.Doc::new("top\nline\nend")
  let edit = doc.linked_doc(from=1, to=2)
  let sibling = doc.linked_doc(from=1, to=2)
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let mark = doc.mark_text(
    p(0, 1),
    p(2, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  edit.set_value("x")
  edit.undo()
  assert_eq(sibling.get_value(), "line")
  assert_true(sibling.find_marks_at(p(1, 2)).any(m => physical_equal(m, mark)))
  edit.redo()
  assert_true(sibling.find_marks_at(p(1, 1)).any(m => physical_equal(m, mark)))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "an inclusive fold start recovers its height on edit and clear" {
  let doc = @model.Doc::new("aaa\nbbb\nccc")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let opts = @model.MarkOptions::new(
    collapsed=true,
    inclusive_left=true,
    inclusive_right=true,
  )
  let _ = doc.mark_text(p(0, 0), p(1, 3), options=opts)
  doc.linked_doc(from=1, to=3).set_value("XX")
  assert_eq(doc.height(), 1.0)
  let one = @model.Doc::new("abc")
  let fold = one.mark_text(p(0, 1), p(0, 3), options=opts)
  one.replace_range("", p(0, 0), to=p(0, 1))
  assert_eq(one.height(), 0.0)
  fold.clear()
  assert_eq(one.height(), 1.0)
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "shared marks keep their extent in overlapping and exactly covered slices" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let parent = @model.Doc::new("top\none\ntwo\nend")
  let a = parent.linked_doc(from=1, to=3)
  let b = parent.linked_doc(from=2, to=4)
  let crossing = parent.mark_text(
    p(0, 1),
    p(3, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  let exact = parent.mark_text(
    p(1, 0),
    p(2, 3),
    options=@model.MarkOptions::new(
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
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "shared undo clips a saved fold to the line restored in the slice" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=3, shared_hist=true)
  let fold = slice.mark_text(
    @selection.Pos::new(1, 0),
    @selection.Pos::new(2, 1),
    options=@model.MarkOptions::new(inclusive_left=true, collapsed=true),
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
test "a clipped edit preserves real marker boundaries" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=3)
  let _ = parent.mark_text(
    p(1, 0),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, inclusive_left=true),
  )
  parent.replace_range("X\nYZ", p(0, 1), to=p(1, 1))
  assert_eq(parent.get_value(), "aX\nYZbb\nccc")
  assert_eq(slice.get_value(), "YZbb\nccc")
  let probes = [(1, 0), (1, 1), (1, 2), (1, 3), (2, 0), (2, 1), (2, 2), (2, 3)]
  let counts = (doc : @model.Doc) => {
    probes.map(c => doc.find_marks_at(p(c.0, c.1)).length())
  }
  assert_eq(counts(parent), [0, 0, 1, 1, 1, 1, 1, 0])
  assert_eq(counts(slice), [0, 0, 0, 0, 1, 1, 1, 0])
}

///|
test "a shared bookmark outside a slice is clipped into it and keeps its column" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  // The slice's copy of the bookmark sits at the end of its only line and
  // stays at column 3 when text is inserted there.
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let other = @model.Doc::new("aaa\nbbb\nccc")
  let middle = other.linked_doc(from=1, to=2)
  let bookmark = other.set_bookmark(p(2, 1), shared=true)
  middle.replace_range("YZ", p(1, 3))
  assert_eq(middle.get_value(), "bbbYZ")
  let at = (c : Int32) => middle.find_marks_at(p(1, c))
  assert_eq([0, 1, 2, 3, 4, 5].map(c => at(c).length()), [0, 0, 0, 1, 0, 0])
  assert_true(physical_equal(at(3)[0], bookmark))
  assert_true(bookmark.find().map(r => r.0) == Some(p(2, 1)))
}

///|
test "undo drops a fold with an empty intersection in the restored slice" {
  let parent = @model.Doc::new("aaa\nbbb\nddd\nccc")
  let slice = parent.linked_doc(from=1, to=4, shared_hist=true)
  let fold = slice.mark_text(
    @selection.Pos::new(2, 1),
    @selection.Pos::new(3, 0),
    options=@model.MarkOptions::new(collapsed=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  assert_true(fold.find_range() is None)
}

///|
test "redo clears an inclusive marker in a fully replaced linked slice" {
  let parent = @model.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let pos = c => @selection.Pos::new(1, c)
  let mark = slice.mark_text(
    pos(0),
    pos(3),
    options=@model.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  parent.set_value("X\nYY")
  assert_true(mark.find_range() is None)
  parent.undo()
  assert_true(mark.find_range() is Some(_))
  parent.redo()
  assert_true(mark.find_range() is None)
}

///|
test "an edit restores a folded line's height; clearing the fold without an editor does not" {
  let doc = @model.Doc::new("aaa\nbbb\nccc")
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let _ = doc.mark_text(
    p(0, 0),
    p(1, 1),
    options=@model.MarkOptions::new(collapsed=true, inclusive_left=true),
  )
  let last = doc.mark_text(
    p(1, 1),
    p(2, 2),
    options=@model.MarkOptions::new(
      collapsed=true,
      inclusive_left=true,
      inclusive_right=true,
    ),
  )
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node:
  // the edit restores the folded line's height, and clearing the fold
  // without an editor leaves the heights as they are.
  let heights = () => [0, 1, 2].map(i => doc.get_line_handle(i).unwrap().height)
  assert_eq(doc.height(), 1.0)
  assert_eq(heights(), [1.0, 0.0, 0.0])
  doc.replace_range("", p(2, 2), to=p(2, 3))
  assert_eq(heights(), [1.0, 0.0, 1.0])
  last.clear()
  assert_eq(heights(), [1.0, 0.0, 1.0])
  assert_eq(doc.height(), 2.0)
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "redo from the parent repeats the slice's original full replacement" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let mark = slice.mark_text(
    @selection.Pos::new(1, 0),
    @selection.Pos::new(1, 3),
    options=@model.MarkOptions::new(inclusive_left=true, inclusive_right=true),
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
  let doc = @model.Doc::new("old")
  doc.set_value("new")
  let line = doc.get_line_handle(0).unwrap()
  doc.undo()
  assert_eq(doc.get_value(), "old")
  assert_true(physical_equal(line, doc.get_line_handle(0).unwrap()))
  doc.redo()
  assert_eq(doc.get_value(), "new")
  assert_true(physical_equal(line, doc.get_line_handle(0).unwrap()))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "undo restores a single fold start when a linked slice grows upwards" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let fold = slice.mark_text(
    p(1, 0),
    p(1, 3),
    options=@model.MarkOptions::new(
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

///|
test "shared undo protects the parent's restored line when edited through a moved slice" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let mark = parent.mark_text(
    p(0, 0),
    p(2, 3),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.first_line(), 2)
  assert_eq(slice.get_value(), "ccc")
  slice.replace_range("!", p(2, 1))
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  assert_eq(slice.get_value(), "ccc")
  assert_true(slice.find_marks_at(p(2, 1)).any(m => physical_equal(m, mark)))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a projected shared range keeps its own endpoints and clear is final" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let parent = @model.Doc::new("aaa\nbbb\nc😀c", first_line=5)
  let slice = parent.linked_doc(from=6, to=7, shared_hist=true)
  let mark = parent.mark_text(
    p(7, 1),
    p(7, 3),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.first_line(), 7)
  assert_true(slice.find_marks_at(p(7, 2)).any(m => physical_equal(m, mark)))
  slice.replace_range("", p(7, 1), to=p(7, 3))
  assert_eq(parent.get_value_lines()[2], "c😀c")
  slice.replace_range("!", p(7, 0))
  assert_eq(parent.get_value_lines()[2], "!c😀c")
  slice.undo()
  parent.set_value("R\nS")
  mark.clear()
  parent.undo()
  slice.replace_range("!", p(slice.first_line(), 1))
  assert_false(parent.get_value_lines()[2] == "c😀c")
  assert_true(slice.get_all_marks().is_empty())
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "shared history can undo a parent replacement from the slice and redo it" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  parent.set_value("X\nY")
  slice.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  assert_eq(slice.get_value(), "ccc")
  parent.redo()
  assert_eq(parent.get_value(), "X\nY")
  assert_eq(slice.get_value(), "Y")
}

///|
test "shared bookmarks follow the original replacement even when the slice sees an insertion" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  for insert_left in [false, true] {
    let parent = @model.Doc::new("aaa\nbbb")
    let slice = parent.linked_doc(from=1, shared_hist=true)
    let mark = parent.set_bookmark(p(1, 0), shared=true, insert_left~)
    parent.replace_range("X", p(0, 0), to=p(1, 0))
    assert_eq(parent.get_value(), "Xbbb")
    assert_eq(slice.get_value(), "Xbbb")
    for doc in [parent, slice] {
      assert_true(doc.find_marks_at(p(0, 1)).any(m => physical_equal(m, mark)))
      assert_true(doc.find_marks_at(p(0, 0)).is_empty())
    }
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a slice replacement keeps shared bookmarks at both surviving boundaries" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let parent = @model.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, shared_hist=true)
  let start = parent.set_bookmark(p(1, 0), shared=true)
  let end = parent.set_bookmark(p(1, 3), shared=true)
  slice.set_value("Z")
  for doc in [parent, slice] {
    assert_true(doc.find_marks_at(p(1, 0)).any(m => physical_equal(m, start)))
    assert_true(doc.find_marks_at(p(1, 1)).any(m => physical_equal(m, end)))
  }
}

///|
test "undo a full replacement preserves a later boundary bookmark" {
  let doc = @model.Doc::new("old")
  doc.set_value("new")
  let pos = @selection.Pos::new(0, 0)
  let mark = doc.set_bookmark(pos)
  doc.undo()
  assert_eq(doc.get_value(), "old")
  assert_true(doc.find_marks_at(pos).any(m => physical_equal(m, mark)))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a link created after a shared mark can regain the mark when its slice moves" {
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let p = (l, c) => @selection.Pos::new(l, c)
  let mark = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  assert_true(slice.get_all_marks().is_empty())
  parent.set_value("X\nY")
  parent.undo()
  assert_true(slice.find_marks_at(p(2, 1)).any(m => physical_equal(m, mark)))
  slice.replace_range("!", p(2, 1))
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "shared folds close on the restored slice's last line" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb\nccc\nddd")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(2, 0),
    p(3, 1),
    options=@model.MarkOptions::new(
      shared=true,
      collapsed=true,
      inclusive_left=true,
    ),
  )
  parent.replace_range("X\nY", p(0, 0), to=p(2, 3))
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  let copy = slice.get_all_marks()[0]
  assert_true(copy.find_side(-1) == Some(p(2, 0)))
  assert_true(copy.find_side(1) == Some(p(2, 3)))
}

///|
test "undo restores a shared mark into a slice that grows upward" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aa\nbb\ncc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(0, 0),
    p(1, 2),
    options=@model.MarkOptions::new(
      shared=true,
      inclusive_left=true,
      inclusive_right=true,
    ),
  )
  parent.replace_range("", p(0, 0), to=p(1, 1))
  parent.undo()
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node:
  // after undo the slice starts at line 0. Its copy of the mark reports the
  // range (0, 0)-(0, 2), yet position lookups find the mark on both restored
  // lines; the parent's mark spans both lines.
  assert_eq(slice.get_value(), "aa\nbb")
  assert_eq(slice.first_line(), 0)
  let ranges = (doc : @model.Doc) => {
    doc
    .get_all_marks()
    .map(m => m.find().map(r => (r.0.line, r.0.ch, r.1.line, r.1.ch)))
  }
  assert_eq(ranges(slice), [Some((0, 0, 0, 2))])
  assert_eq(ranges(parent), [Some((0, 0, 1, 2))])
  let found = (line : Int32) => {
    [0, 1, 2].map(c => slice.find_marks_at(p(line, c)).length())
  }
  assert_eq(found(0), [1, 1, 1])
  assert_eq(found(1), [1, 1, 1])
}

///|
test "linking a slice disjoint from a shared read-only range keeps the undo stack" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  let parent = shared_read_only_parent()
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  assert_true(slice.get_all_marks().is_empty())
  parent.undo()
  assert_eq(parent.get_value(), "aa\nbb\ncc")
  assert_eq(slice.get_value(), "bb")
}

///|
test "linking a slice that contains a shared read-only range clears the undo stack" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node:
  // copying the read-only range into the new link clears the shared history,
  // so the parent's undo does nothing.
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = shared_read_only_parent()
  let containing = parent.linked_doc(from=2, to=3, shared_hist=true)
  assert_eq([0, 1, 2].map(c => containing.find_marks_at(p(2, c)).length()), [
    1, 1, 1,
  ])
  parent.undo()
  assert_eq(parent.get_value(), "Xaa\nbb\ncc")
}

///|
fn shared_read_only_parent() -> @model.Doc {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aa\nbb\ncc")
  let _ = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@model.MarkOptions::new(
      shared=true,
      read_only=true,
      clear_when_empty=false,
    ),
  )
  parent.replace_range("X", p(0, 0))
  parent
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "selection undo skips entries clipping to the current cursor" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aa\nbb\ncc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  slice.set_cursor(p(1, 1))
  slice.set_cursor(p(1, 0))
  parent.set_cursor(p(0, 1))
  slice.undo_selection()
  assert_true(slice.get_cursor() == p(1, 1))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "redo reads the original source when linked boundary lines have different prefixes" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  parent.replace_range("XY", p(0, 2), to=p(1, 1))
  assert_eq(slice.get_value(), "XYbb")
  slice.undo()
  assert_eq(parent.get_value(), "aaa\nbbb")
  parent.redo()
  assert_eq(parent.get_value(), "aaXYbb")
}
