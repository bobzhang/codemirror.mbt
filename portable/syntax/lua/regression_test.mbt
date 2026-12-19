// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @lua.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "a closer of the wrong level does not eat the real one" {
  let out = rendered("local s = [[a]=]]\nprint(1)")
  assert_eq(
    out[1],
    "[function+builtin print][punctuation (][number 1][punctuation )]",
  )
  let out = rendered("--[=[ return t[i]]=]\nprint(1)")
  assert_eq(out[0], "[comment --[=[ return t[i]]=]]")
  assert_eq(
    out[1],
    "[function+builtin print][punctuation (][number 1][punctuation )]",
  )
}
