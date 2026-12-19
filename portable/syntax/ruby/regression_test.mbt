// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @ruby.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "a quoted heredoc terminator may start with a space" {
  let out = rendered("s = <<' EOF'\n EOF\nputs 1")
  assert_eq(out[1], "[string  EOF]")
  assert_eq(out[2], "[function+builtin puts] [number 1]")
}

///|
test "n%i+1 is a modulo, not a %i literal" {
  let out = rendered("n%i+1\nputs 1")
  assert_eq(
    out[0],
    "[variable n][operator %][variable i][operator +][number 1]",
  )
  assert_eq(out[1], "[function+builtin puts] [number 1]")
}

///|
test "an interpolation spans lines inside a heredoc" {
  let out = rendered("s = <<~EOF\n  #{\n    foo + 1\n  }\nEOF\nputs 1")
  assert_eq(out[2], "    [variable foo] [operator +] [number 1]")
  assert_eq(out[3], "  [escape }]")
  assert_eq(out[4], "[string EOF]")
  assert_eq(out[5], "[function+builtin puts] [number 1]")
}
