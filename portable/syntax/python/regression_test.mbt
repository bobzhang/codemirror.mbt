// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @python.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "a format spec may start with =" {
  let out = rendered("s = f\"\"\"{-42:=#10x}\"\"\"\nx = 1")
  assert_eq(
    out[0],
    "[variable s] [operator =] [string f\"\"\"][escape {][operator -][number 42][escape :][string =#10x][escape }][string \"\"\"]",
  )
  assert_eq(out[1], "[variable x] [operator =] [number 1]")
}
