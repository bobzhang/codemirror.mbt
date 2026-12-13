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
test "an unlinked document can be disposed while its peer keeps its history" {
  let doc = @model.Doc::new("one\ntwo\nthree")
  let child = doc.linked_doc(shared_hist=true, from=1, to=3)
  let sibling = doc.linked_doc(shared_hist=true, from=0, to=2)
  ignore(
    doc.mark_text(
      pos(1, 0),
      pos(2, 1),
      options=@model.MarkOptions::new(shared=true),
    ),
  )
  child.replace_range("y", pos(1, 0))
  assert_eq(doc.get_line(1), Some("ytwo"))
  child.unlink_doc(doc)
  child.dispose()
  // The documents still linked to each other keep their shared history.
  assert_eq(sibling.history_size().0, 1)
  doc.replace_range("z", pos(0, 0))
  assert_eq(doc.get_value(), "zone\nytwo\nthree")
  doc.undo()
  assert_eq(doc.get_value(), "one\nytwo\nthree")
  assert_eq(sibling.get_value(), "one\nytwo")
}

///|
test "panic dispose refuses a linked document" {
  let doc = @model.Doc::new("one\ntwo")
  ignore(doc.linked_doc())
  doc.dispose()
}

///|
test "deleting most of a large document collapses the tree" {
  let lines = Array::makei(275, i => "line \{i}")
  let doc = @model.Doc::new(lines.join("\n"))
  let kept = doc.get_line_handle(272).unwrap()
  doc.replace_range("", pos(5, 0), to=pos(270, 0))
  assert_eq(doc.line_count(), 10)
  assert_eq(@model.line_no(kept), Some(7))
  assert_eq(doc.get_line(7), Some("line 272"))
  doc.dispose()
}

///|
test "dispose clears the handlers of a line emitter the caller kept" {
  let doc = @model.Doc::new("one\ntwo")
  let line = doc.get_line_handle(0).unwrap()
  ignore(line.on("delete", _ => ()))
  let emitter = line.emitter()
  assert_eq(emitter.has_handler("delete"), true)
  doc.dispose()
  assert_eq(emitter.has_handler("delete"), false)
}

///|
test "clear_on_enter clears without registering a self-capturing handler" {
  let doc = @model.Doc::new("abcdef")
  let marker = doc.mark_text(
    pos(0, 1),
    pos(0, 5),
    options=@model.MarkOptions::new(collapsed=true, clear_on_enter=true),
  )
  // No hidden handler on the marker's emitter that would form an RC cycle.
  assert_eq(marker.emitter().has_handler("beforeCursorEnter"), false)
  let log = []
  ignore(
    marker.on("beforeCursorEnter", _ => log.push(marker.find_range() is None)),
  )
  // Entering the collapsed mark clears it first, then runs user listeners.
  doc.set_cursor(pos(0, 3))
  assert_true(marker.find_range() is None)
  assert_eq(log, [true])
  doc.dispose()
}
