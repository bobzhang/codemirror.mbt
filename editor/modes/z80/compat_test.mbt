///|
test "the standalone and editor packages share the z80 tokenizer" {
  assert_eq(@z80.tokenize_line("nop"), @shared.tokenize_line("nop"))
}
