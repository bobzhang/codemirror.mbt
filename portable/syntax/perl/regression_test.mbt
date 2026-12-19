// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @perl.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "a quoted heredoc terminator may start with a space" {
  let out = rendered("my $s = <<' EOF';\n EOF\nprint 1;")
  assert_eq(out[1], "[string  EOF]")
  assert_eq(out[2], "[function+builtin print] [number 1][punctuation ;]")
}

///|
test "x next to an operator stays a name" {
  let out = rendered("!xml_ok(); f(x=>1);")
  assert_eq(
    out[0],
    "[operator !][function xml_ok][punctuation ();] [function f][punctuation (][property x][operator =>][number 1][punctuation );]",
  )
}

///|
test "sub s is a function, not a substitution" {
  let out = rendered("sub s { return 1; }\nprint 2;")
  assert_eq(
    out[0],
    "[keyword sub] [function+declaration s] [punctuation {] [keyword return] [number 1][punctuation ;] [punctuation }]",
  )
  assert_eq(out[1], "[function+builtin print] [number 2][punctuation ;]")
}
