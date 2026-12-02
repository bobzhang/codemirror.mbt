///|
fn pos(line : Int32, ch : Int32) -> @selection.Pos {
  @selection.Pos::new(line, ch)
}

///|
test "dispose detaches lines, marks, handlers and history" {
  let doc = @model.Doc::new("one\ntwo\nthree")
  let line = doc.get_line_handle(1).unwrap()
  let mark = doc.mark_text(pos(0, 1), pos(1, 2))
  ignore(doc.on("change", _ => ()))
  doc.replace_range("x", pos(2, 0))
  assert_eq(@model.line_no(line), Some(1))
  assert_eq(doc.history_size().0, 1)
  doc.dispose()
  // Lines behave like deleted lines, and marks no longer cover any.
  assert_eq(@model.line_no(line), None)
  assert_true(mark.find() is None)
  assert_eq(doc.emitter().has_handler("change"), false)
  assert_eq(doc.history_size().0, 0)
}

///|
test "dispose unlinks linked documents and keeps the others usable" {
  let doc = @model.Doc::new("one\ntwo\nthree")
  let child = doc.linked_doc(shared_hist=true, from=1, to=3)
  let shared = doc.mark_text(
    pos(1, 0),
    pos(2, 1),
    options=@model.MarkOptions::new(shared=true),
  )
  ignore(shared)
  child.replace_range("y", pos(1, 0))
  assert_eq(doc.get_line(1), Some("ytwo"))
  child.dispose()
  let linked = []
  doc.iter_linked_docs((d, _) => linked.push(d.id))
  assert_eq(linked, [])
  // The parent keeps working, with its own history.
  doc.replace_range("z", pos(0, 0))
  assert_eq(doc.get_value(), "zone\nytwo\nthree")
  doc.undo()
  assert_eq(doc.get_value(), "one\nytwo\nthree")
  doc.dispose()
}
