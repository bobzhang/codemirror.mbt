///|
test "the old diff and tokenizer paths share portable spans" {
  let old : Array[Array[@tokenizer.Span]] = @diff.tokenize("+🌍\r\n")
  let new : @shared_tokenizer.Span = old[0][0]
  assert_eq(new, { start: 0, end: 3, style: Some("positive"), })
  assert_eq(old, @shared.tokenize("+🌍\r\n"))
  assert_eq(@tokenizer.Line::new("\tx", tab_size=4).column(1), 4)
}
