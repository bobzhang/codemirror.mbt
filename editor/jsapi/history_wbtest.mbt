///|
test "JavaScript history round-trips full replacements and accepts older range events" {
  ignore(install_global())
  let doc = @core.Doc::new("old")
  let start = @core.Pos::new(0, 0)
  let end = @core.Pos::new(0, 3)
  let mark = doc.mark_text(
    start,
    end,
    options=@core.MarkOptions::new(inclusive_left=true, inclusive_right=true),
  )
  doc.set_value("new")
  doc.undo()
  assert_true(mark.find_range() is Some(_))
  let (done, undone) = doc.get_history()
  doc.set_history(
    hist_events_of(hist_events_to(done)),
    hist_events_of(hist_events_to(undone)),
  )
  doc.redo()
  assert_true(mark.find_range() is None)
  let legacy = @core.HistChange::new(start, end, ["old"])
  let events = hist_events_to([Changes(@core.ChangeEvent::new([legacy]))])
  assert_true(events.index(0).get("changes").index(0).get("full").is_nullish())
  guard hist_events_of(events)[0] is Changes(event) else {
    fail("expected a range change")
  }
  assert_false(event.changes()[0].full)
}

///|
test "JavaScript history preserves inverse edits across divergent linked views" {
  ignore(install_global())
  let p = (l, c) => @core.Pos::new(l, c)
  let parent = @core.Doc::new("aaa\nbbb")
  let slice = parent.linked_doc(from=1, to=2, shared_hist=true)
  parent.replace_range("XY", p(0, 2), to=p(1, 1))
  let (d, u) = slice.get_history()
  slice.set_history(
    hist_events_of(hist_events_to(d)),
    hist_events_of(hist_events_to(u)),
  )
  slice.undo()
  assert_eq(parent.get_value(), "aaa\nbbb")
  slice.redo()
  assert_eq(parent.get_value(), "aaXYbb")
}

///|
test "exported view history restores divergent text in the linked group and a fresh copy" {
  let p = (l, c) => @core.Pos::new(l, c)
  let root = @core.Doc::new("aaa\nbbb")
  let view = root.linked_doc(from=1, to=2, shared_hist=true)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  view.set_value("Z")
  let (done, undone) = view.get_history()
  let done = hist_events_to(done)
  let undone = hist_events_to(undone)
  let copy = @core.Doc::new("Z", first_line=view.first_line())
  for doc in [view, copy] {
    doc.set_history(hist_events_of(done), hist_events_of(undone))
    doc.undo()
    assert_eq(doc.get_value(), "XYbb")
    assert_eq(root.get_value(), "aaXYbb")
    doc.redo()
    assert_eq(doc.get_value(), "Z")
    if physical_equal(doc, view) {
      assert_eq(root.get_value(), "Zbb")
      view.undo()
    }
  }
}
