///|
test "abandoning a raw YAML reader keeps its physical source out of the document state" {
  let state = State::new()
  let text = "abc".repeat(2000)
  for limit in [1, 3] {
    let read = state.raw_line_reader(
      @tokenizer.Line::new(text).segment(0, limit),
    )
    assert_eq(read(0, 0), (1, None))
    assert_true(state.editor_key_search.val is None)
  }
}
