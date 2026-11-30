///|
test "the editor package uses the standalone idl tokenizer" {
  assert_eq(@idl.tokenize_line("and"), @shared.tokenize_line("and"))
}
