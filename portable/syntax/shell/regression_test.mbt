// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @shell.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "an assignment value does not hide the command inside it" {
  let out = rendered(
    "x=$(echo hi)\nx=\"$(date +%s)\"\nx=1;echo hi\narr=(1 2 3) cmd",
  )
  assert_eq(
    out[0],
    "[variable+declaration x][operator =][punctuation $(][function+builtin echo] hi[punctuation )]",
  )
  assert_eq(
    out[1],
    "[variable+declaration x][operator =][string \"][escape $(][function date] +%s[escape )][string \"]",
  )
  assert_eq(
    out[2],
    "[variable+declaration x][operator =]1[punctuation ;][function+builtin echo] hi",
  )
  assert_eq(
    out[3],
    "[variable+declaration arr][operator =][punctuation (][number 1] [number 2] [number 3][punctuation )] [function cmd]",
  )
}

///|
test "a substitution spans lines inside a heredoc" {
  let out = rendered("cat <<EOF\n$(\n  echo hi\n)\nEOF\necho after")
  assert_eq(out[2], "  [function+builtin echo] hi")
  assert_eq(out[4], "[string EOF]")
  assert_eq(out[5], "[function+builtin echo] after")
}

///|
test "a heredoc body starts after the quote closes" {
  let out = rendered("cat <<EOF; echo \"a\nb\"\nbody\nEOF\necho after")
  assert_eq(out[1], "[string b\"]")
  assert_eq(out[2], "[string body]")
  assert_eq(out[3], "[string EOF]")
  assert_eq(out[4], "[function+builtin echo] after")
}

///|
test "length and indirection name a variable" {
  let out = rendered("echo ${#foo} ${!bar}")
  assert_eq(
    out[0],
    "[function+builtin echo] [variable ${][operator #][variable foo}] [variable ${][operator !][variable bar}]",
  )
}

///|
test "for (( is arithmetic" {
  let out = rendered("for ((i = 0; i < 10; i++)); do")
  assert_eq(
    out[0],
    "[keyword for] [punctuation ((][variable i] [operator =] [number 0][punctuation ;] [variable i] [operator <] [number 10][punctuation ;] [variable i][operator ++][punctuation ));] [keyword do]",
  )
}
