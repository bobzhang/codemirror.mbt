///|
test "both HTMLMixed module paths embed the same child tokenizers" {
  let s : @shared.State = @htmlmixed.State::new()
  let old : @htmlmixed.State = s
  let line = "<style>a{color:red}</style><script>let x=1</script>"
  assert_eq(old.tokenize_line(line), @shared.tokenize(line)[0])
}
