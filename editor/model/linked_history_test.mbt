// Linked-document regression cases harvested from draft PR #160
// (https://github.com/bobzhang/codemirror.mbt/pull/160). Cases marked
// "Expects draft #160" assert #160's behaviour, which has not been compared
// with upstream CodeMirror 5 yet. Cases marked "Port differs from upstream"
// assert upstream's behaviour, checked by running its src/model/Doc.js in
// Node, and fail on main.

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "undo own marker on divergent boundary" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(1, 1),
    p(1, 3),
    options=@model.MarkOptions::new(shared=true),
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
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "nested disjoint link regains mark" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let _ = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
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
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "reactivated dormant mark clears on enter" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let mark = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, clear_on_enter=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(slice.get_all_marks().length(), 1)
  slice.set_cursor(p(2, 1))
  assert_true(mark.explicitly_cleared())
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "partial line full replace roundtrip" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb")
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
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let edit = parent.linked_doc(from=0, to=2, shared_hist=true)
  let other = parent.linked_doc(from=1, to=3, shared_hist=true)
  parent.replace_range("X", p(1, 1), to=p(2, 2))
  assert_eq(edit.get_value(), "aaa\nbX")
  assert_eq(other.get_value(), "bXc")
  edit.set_value("N\nM")
  assert_eq(other.get_value(), "Mc")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "project from the history group's root" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb\nccc")
  let parent = root.linked_doc()
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  let _ = parent.mark_text(
    p(2, 0),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  parent.set_value("X\nY")
  parent.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  assert_eq(slice.get_value(), "ccc")
  slice.replace_range("!", p(2, 1))
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "independent history preserves shared range on undo" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("abc")
  let view = root.linked_doc()
  let mark = root.mark_text(
    p(0, 0),
    p(0, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  view.set_value("xyz")
  view.undo()
  assert_eq(view.get_all_marks().length(), 1)
  assert_true(mark.find_range() is Some(_))
  root.replace_range("!", p(0, 1))
  assert_eq(root.get_value(), "abc")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "link joined while mark was hidden" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("abc")
  let _ = root.mark_text(
    p(0, 0),
    p(0, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.set_value("xyz")
  let view = root.linked_doc(shared_hist=true)
  root.undo()
  view.replace_range("!", p(0, 1))
  assert_eq(root.get_value(), "abc")
}

///|
test "coalesced shared insertions retain the full multiline redo payload" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  // The parent's cursor starts inside the slice: with the default cursor on
  // line 0, undoing from the slice throws in upstream too. A `*` origin
  // merges the edits regardless of timing.
  let p = (l, c) => @selection.Pos::new(l, c)
  let parent = @model.Doc::new("a\nb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  parent.set_cursor(p(1, 0))
  parent.replace_range("x", p(1, 1), origin="*insert")
  parent.replace_range("\ny", p(1, 2), origin="*insert")
  parent.replace_range("z", p(2, 1), origin="*insert")
  assert_eq(parent.history_size().0, 1)
  slice.undo()
  assert_eq(parent.get_value(), "a\nb")
  slice.redo()
  assert_eq(parent.get_value(), "a\nbx\nyz")
}

///|
test "undoing and redoing a shared-history marker leaves its text in place" {
  let doc = @model.Doc::new("text")
  let view = doc.linked_doc(shared_hist=true)
  let p = c => @selection.Pos::new(0, c)
  let mark = doc.mark_text(
    p(1),
    p(3),
    options=@model.MarkOptions::new(add_to_history=true),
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
  let parent = @model.Doc::new("aaa\nbbb\nccc")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  slice.replace_range("X", @selection.Pos::new(1, 1))
  parent.set_value("Y\nZ")
  parent.undo()
  assert_eq(slice.get_value(), "ccc")
  parent.undo()
  assert_eq(parent.get_value(), "aaa\nbbb\nccc")
  parent.redo()
  assert_eq(parent.get_value(), "aaa\nbXbb\nccc")
}

///|
test "a detached or copied slice redoes against its own boundary text" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let slice = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  let copy = slice.copy(copy_history=true)
  root.unlink_doc(slice)
  for doc in [slice, copy] {
    assert_eq(doc.get_value(), "XYbb")
    doc.undo()
    // Undo must change the slice, so the redo below is really exercised.
    assert_true(doc.get_value() != "XYbb")
    doc.redo()
    assert_eq(doc.get_value(), "XYbb")
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a shared mark keeps its real exclusive endpoint on a divergent line" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let slice = root.linked_doc(from=1, to=2, shared_hist=true)
  let _ = root.mark_text(
    p(1, 1),
    p(1, 3),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.replace_range("XY", p(0, 1), to=p(1, 1))
  let mark = slice.get_all_marks()[0]
  assert_true(mark.find_range() == Some((p(0, 2), p(0, 4))))
  slice.replace_range("z", p(0, 4))
  assert_eq(slice.get_value(), "XYbbz")
  assert_true(mark.find_range() == Some((p(0, 2), p(0, 4))))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "both documents recover the text removed by a divergent slice edit" {
  let p = (l, c) => @selection.Pos::new(l, c)
  for shared_hist in [true, false] {
    let root = @model.Doc::new("aaa\nbbb")
    let view = root.linked_doc(from=1, to=2, shared_hist~)
    root.replace_range("XY", p(0, 2), to=p(1, 1))
    view.set_value("Z")
    let history = if shared_hist { root } else { view }
    let copy = view.copy(copy_history=true)
    copy.undo()
    assert_eq(copy.get_value(), "XYbb")
    for _ in 0..<2 {
      history.undo()
      assert_eq(root.get_value(), "aaXYbb")
      assert_eq(view.get_value(), "XYbb")
      view.redo()
      assert_eq(root.get_value(), "Zbb")
      assert_eq(view.get_value(), "Z")
    }
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "independent linked histories preserve each shared range's own columns" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2)
  let _ = root.mark_text(
    p(1, 1),
    p(1, 3),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.replace_range("XY", p(0, 1), to=p(1, 1))
  let mark = view.get_all_marks()[0]
  root.replace_range("!", p(0, 0))
  root.undo()
  assert_true(mark.find_range() == Some((p(0, 2), p(0, 4))))
  view.replace_range("z", p(0, 3))
  assert_eq(view.get_value(), "XYbb")
}

///|
test "selection undo can restore the text that contained the previous cursor" {
  for linked in [true, false] {
    let doc = @model.Doc::new("abc")
    if linked {
      ignore(doc.linked_doc())
    }
    doc.set_cursor(@selection.Pos::new(0, 3))
    doc.clear_history()
    doc.replace_range(
      "",
      @selection.Pos::new(0, 0),
      to=@selection.Pos::new(0, 3),
    )
    doc.undo_selection()
    assert_eq(doc.get_value(), "abc")
    assert_true(doc.get_cursor() == @selection.Pos::new(0, 3))
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "undo of a crossing edit restores the divergent part visible in a slice" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb\nccc")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  assert_eq(view.get_value(), "XYbb")
  root.replace_range("T\nU", p(0, 0), to=p(1, 2))
  assert_eq(view.get_value(), "T")
  view.undo()
  assert_eq(root.get_value(), "aaXYbb\nccc")
  assert_eq(view.get_value(), "XYbb")
  view.redo()
  assert_eq(root.get_value(), "T\nUc")
  assert_eq(view.get_value(), "T")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "later child and beforeChange receive the parent's own undo text" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  view.replace_range("Z", p(0, 0), to=p(0, 4))
  let child = view.linked_doc(shared_hist=true)
  let seen = []
  let _ = view.on("beforeChange", args => {
    if args[1] is BeforeChangeArg(change) {
      seen.push(change.text().join("\n"))
    }
  })
  view.undo()
  assert_eq(seen, ["XYbb"])
  assert_eq(view.get_value(), "XYbb")
  assert_eq(child.get_value(), "XYbb")
  assert_eq(root.get_value(), "aaXYbb")
}

///|
test "an imported slice history uses the exported text in a former parent" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  view.set_value("Z")
  let (done, undone) = view.get_history()
  root.unlink_doc(view)
  root.set_value("Z")
  root.set_history(done, undone)
  root.undo()
  assert_eq(root.get_value(), "XYbb")
}

///|
test "undo preserves the absence of a read-only range on a divergent prefix" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  let _ = root.mark_text(
    p(0, 0),
    p(0, 1),
    options=@model.MarkOptions::new(
      shared=true,
      read_only=true,
      inclusive_left=true,
    ),
  )
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  root.replace_range("!", p(0, 3))
  let child = view.linked_doc(shared_hist=true)
  root.undo()
  assert_eq(view.get_value(), "XYbb")
  assert_true(view.get_all_marks().is_empty())
  assert_true(child.get_all_marks().is_empty())
}

///|
test "clipping one side of an edit preserves the other side's local affinity" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("000\naaa\nbbb")
  let view = root.linked_doc(from=2, to=3, shared_hist=true)
  root.replace_range("XY", p(1, 2), to=p(2, 1))
  let _ = root.mark_text(
    p(1, 2),
    p(1, 6),
    options=@model.MarkOptions::new(shared=true),
  )
  view.replace_range("ZZ", p(1, 4))
  root.replace_range("Q", p(0, 0), to=p(1, 4))
  assert_eq(view.get_value(), "QZZ")
  assert_true(view.get_all_marks().is_empty())
}

///|
test "matching text does not imply matching saved read-only ranges" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\naaa")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  let _ = root.mark_text(
    p(0, 0),
    p(0, 1),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.replace_range("aa", p(0, 2), to=p(1, 1))
  root.replace_range("", p(0, 4), to=p(0, 6))
  assert_eq(view.get_value(), root.get_value())
  assert_true(view.get_all_marks().is_empty())
  root.replace_range("!", p(0, 3))
  assert_eq(root.get_value(), "aaa!a")
  assert_eq(view.get_value(), "aaa!a")
  root.undo()
  assert_eq(root.get_value(), "aaaa")
  assert_eq(view.get_value(), "aaaa")
  // Upstream (src/model/Doc.js in Node): the root keeps its own read-only
  // range and the view still has none.
  assert_true(view.get_all_marks().is_empty())
  let ranges = root
    .get_all_marks()
    .map(m => m.find().map(r => (r.0.line, r.0.ch, r.1.line, r.1.ch)))
  assert_eq(ranges, [Some((0, 0, 0, 1))])
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "links created between history export and import inherit their parent's edit" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  root.replace_range("Z", p(0, 0), to=p(0, 4))
  let (done, undone) = view.get_history()
  let root_copy = root.linked_doc(shared_hist=true)
  let view_copy = view.linked_doc(shared_hist=true)
  view.set_history(done, undone)
  view.undo()
  assert_eq(root_copy.get_value(), "aaXYbb")
  assert_eq(view_copy.get_value(), "XYbb")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "export preserves a nested view whose edit matches the root" {
  let p = (l, c) => @selection.Pos::new(l, c)
  for roundtrip in [false, true] {
    let root = @model.Doc::new("A\nB\nBAB")
    let mid = root.linked_doc(from=1, to=3, shared_hist=true)
    let leaf = mid.linked_doc(from=2, to=3, shared_hist=true)
    root.replace_range("", p(0, 1), to=p(1, 0))
    root.replace_range("", p(0, 2), to=p(1, 0))
    assert_eq([root.get_value(), mid.get_value(), leaf.get_value()], [
      "ABBAB", "BBAB", "BAB",
    ])
    root.replace_range("Q", p(0, 2), to=p(0, 3))
    if roundtrip {
      let (done, undone) = root.get_history()
      root.set_history(done, undone)
    }
    root.undo()
    assert_eq([root.get_value(), mid.get_value(), leaf.get_value()], [
      "ABBAB", "BBAB", "BAB",
    ])
  }
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a newly linked child inherits its immediate parent's marker columns" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let mid = root.linked_doc(from=1, shared_hist=true)
  let _ = root.mark_text(
    p(1, 1),
    p(1, 3),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.replace_range("XY", p(0, 1), to=p(1, 1))
  assert_eq(mid.get_value(), "XYbb")
  let leaf = mid.linked_doc(shared_hist=true)
  assert_true(mid.get_all_marks()[0].find_range() == Some((p(0, 2), p(0, 4))))
  assert_true(
    leaf.get_all_marks()[0].find_range() == mid.get_all_marks()[0].find_range(),
  )
}

///|
test "deleting a local range on a nonempty line clears its shared copy" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1)
  let mark = root.mark_text(
    p(0, 0),
    p(1, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  root.replace_range("", p(1, 0), to=p(1, 1))
  assert_eq(view.get_value(), "bb")
  assert_true(mark.find_side(1) == Some(p(1, 0)))
  assert_eq(view.get_all_marks().length(), 0)
}

///|
#skip("Port differs from upstream CodeMirror 5: after unlinking and one undo, the document holding the copied history still reports clean")
test "unlinking gives the other document a fresh history generation" {
  // Expected values from upstream CodeMirror 5's src/model/Doc.js in Node.
  let doc = @model.Doc::new("a")
  let child = doc.linked_doc(shared_hist=true)
  child.mark_clean()
  doc.replace_range("X", @selection.Pos::new(0, 1))
  assert_false(child.is_clean())
  // `child.unlink_doc(doc)` keeps the original history on `child` and gives
  // `doc` a copy that starts a new generation.
  child.unlink_doc(doc)
  assert_false(child.is_clean())
  assert_true(doc.is_clean())
  doc.undo()
  assert_eq(doc.get_value(), "a")
  assert_false(doc.is_clean())
  child.undo()
  assert_eq(child.get_value(), "a")
  assert_true(child.is_clean())
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "later child restoring a hidden mark after unlink cannot clear the parent" {
  let p = c => @selection.Pos::new(0, c)
  let root = @model.Doc::new("abc")
  let view = root.linked_doc(shared_hist=true)
  let mark = root.mark_text(
    p(0),
    p(2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  root.set_value("xyz")
  let child = view.linked_doc(shared_hist=true)
  view.unlink_doc(child)
  child.undo()
  assert_eq(child.get_value(), "abc")
  assert_eq(child.get_all_marks().length(), 1)
  child.get_all_marks()[0].clear()
  root.undo()
  assert_true(!mark.explicitly_cleared())
  assert_eq(root.get_all_marks().length(), 1)
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "unlink separates a shared stack across a view with imported history" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let mid = root.linked_doc(shared_hist=true)
  let leaf = mid.linked_doc(from=1, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  root.replace_range("Z", p(0, 0), to=p(0, 4))
  let (done, undone) = mid.get_history()
  mid.set_history(done, undone)
  root.unlink_doc(mid)
  let size = root.history_size()
  leaf.undo()
  assert_eq(leaf.get_value(), "XYbb")
  assert_eq(root.history_size(), size)
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "a nested bookmark is copied at the immediate parent's column" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1)
  let _ = root.set_bookmark(p(1, 1), shared=true)
  root.replace_range("XY", p(0, 1), to=p(1, 1))
  let child = view.linked_doc()
  assert_true(root.get_all_marks()[0].find_side(1) == Some(p(0, 3)))
  assert_true(view.get_all_marks()[0].find_side(1) == Some(p(0, 2)))
  assert_true(child.get_all_marks()[0].find_side(1) == Some(p(0, 2)))
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "saved history through a detached mirror" {
  let p = (l, c) => @selection.Pos::new(l, c)
  for restore in [false, true] {
    let root = @model.Doc::new("aaa\nbbb")
    let mirror = root.linked_doc(shared_hist=true)
    let slice = mirror.linked_doc(from=1, shared_hist=true)
    root.replace_range("XY", p(0, 2), to=p(1, 1))
    root.set_value("Z")
    let (done, undone) = slice.get_history()
    root.unlink_doc(mirror)
    if restore {
      slice.set_history(done, undone)
    }
    slice.undo()
    assert_eq([mirror.get_value(), slice.get_value()], ["aaXYbb", "XYbb"])
  }
}

///|
test "detached slice undo" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("a\nb")
  let view = root.linked_doc(from=1, shared_hist=true)
  root.replace_range("!", p(1, 1))
  root.unlink_doc(view)
  view.undo()
  assert_eq(view.get_value(), "b")
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "unlink child directly from root with root-only saved marker" {
  let p = c => @selection.Pos::new(0, c)
  for cut in [false, true] {
    let root = @model.Doc::new("abc")
    let _ = root.mark_text(
      p(0),
      p(2),
      options=@model.MarkOptions::new(shared=true, read_only=true),
    )
    root.set_value("xyz")
    let child = root.linked_doc(shared_hist=true)
    if cut {
      root.unlink_doc(child)
    }
    child.undo()
    assert_eq(child.get_value(), "abc")
    child.replace_range("!", p(1))
    assert_eq(child.get_value(), "abc")
  }
}

///|
test "shared range ending on empty slice boundary" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("aaa\nb")
  let child = root.linked_doc(from=1)
  let mark = root.mark_text(
    p(0, 0),
    p(1, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  root.replace_range("", p(1, 0), to=p(1, 1))
  assert_true(mark.find_side(1) == Some(p(1, 0)))
  let fresh = root.linked_doc(from=1)
  assert_eq(fresh.get_all_marks().length(), 0)
  assert_eq(child.get_all_marks().length(), 0)
}

///|
#skip("Expects draft #160 linked-document behaviour; not yet checked against upstream CodeMirror 5")
test "fresh nested view keeps interior of a shared read-only range" {
  let p = (l, c) => @selection.Pos::new(l, c)
  let root = @model.Doc::new("top\none\nbottom")
  let view = root.linked_doc(from=1, to=2)
  let _ = root.mark_text(
    p(0, 1),
    p(2, 2),
    options=@model.MarkOptions::new(shared=true, read_only=true),
  )
  view.set_value("")
  assert_eq(view.get_all_marks().length(), 1)
  let child = view.linked_doc()
  view.set_value("XX")
  child.replace_range("!", p(1, 1))
  assert_eq(root.get_value(), "top\nXX\nbottom")
}
