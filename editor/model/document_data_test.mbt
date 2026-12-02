///|
test "a change with no text is not a whole-line update" {
  let doc = @model.Doc::new("a\nb")
  let at = (line, ch) => @selection.Pos::new(line, ch)
  let empty = @model.ChangeObj::new(at(0, 0), at(1, 0), [])
  assert_eq(@model.is_whole_line_update(doc, empty), false)
  let whole = @model.ChangeObj::new(at(0, 0), at(1, 0), ["x", ""])
  assert_eq(@model.is_whole_line_update(doc, whole), true)
  let partial = @model.ChangeObj::new(at(0, 1), at(1, 0), ["x", ""])
  assert_eq(@model.is_whole_line_update(doc, partial), false)
}
