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
