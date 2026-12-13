// The text a line shows across folds.

///|
test "visible text joins folds that end later lines onto a line" {
  let p = (l : Int32, c : Int32) => @selection.Pos::new(l, c)
  let doc = @model.Doc::new("abc\ndef\nghi\njkl")
  ignore(
    doc.mark_text(
      p(0, 1),
      p(1, 2),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  ignore(
    doc.mark_text(
      p(1, 2),
      p(2, 1),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  let line = (n : Int32) => doc.get_line_handle(n).unwrap()
  // Line 0 shows "a", then line 1 from 2 (nothing: the second fold starts
  // there), then line 2 from 1.
  inspect(@model.visible_text(line(0)), content="ahi")
  inspect(@model.visible_text(line(3)), content="jkl")
}

///|
test "visible text of a fold's middle line given height again" {
  let p = (l : Int32, c : Int32) => @selection.Pos::new(l, c)
  // Without an editor, an edit gives a hidden line a height again: its
  // visible text is its visual line's, never a slice out of bounds.
  let doc = @model.Doc::new("a\nbbbb\ncccccccccc")
  ignore(
    doc.mark_text(
      p(0, 1),
      p(2, 9),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  doc.replace_range("x", p(1, 0))
  inspect(@model.visible_text(doc.get_line_handle(1).unwrap()), content="ac")
}
