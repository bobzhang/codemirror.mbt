///|
fn first(text : String) -> (String, String?) {
  let span = @haxe.State::new().tokenize_line(text)[0]
  (text[span.start:span.end].to_owned(), span.style)
}

///|
test "Haxe number, regexp, metadata and UTF-16 boundaries" {
  for
    (src, text, style) in [
      ("1.23..8", "1.2", "number"),
      ("1..2", "1", "number"),
      ("0xnone", "0x", "number"),
      ("-12e-3;", "-12e-3", "number"),
      ("2e+", "2", "number"),
      ("~/a\\/b/gimx", "~/a\\/b/gim", "string-2"),
      ("@:meta.thing", "@:meta", "meta"),
      ("#if js", "#if js", "meta"),
      ("😀var", "😀", "variable"),
    ] {
    assert_eq(first(src), (text, Some(style)))
  }
  assert_eq(@haxe.tokenize("class X\r\n\n").length(), 3)
}

///|
test "parser states keep local variables, indentation and multiline tokens" {
  let st = @haxe.State::new(indent_unit=3)
  ignore(st.tokenize_line("class Main {"))
  assert_eq(st.indent("x"), 3)
  assert_eq(st.indent("}"), 0)
  let args = st.tokenize_line("  function f(a:Int) {")
  assert_true(args.any(t => t.style == Some("def")))
  let body = st.tokenize_line("\treturn a;", tab_size=4)
  assert_true(body.any(t => t.style == Some("variable-2")))
  assert_eq(st.tokenize_line("/* hi")[0].style, Some("comment"))
  assert_eq(st.tokenize_line("*/ return")[0].style, Some("comment"))
  assert_eq(st.tokenize_line("\"string\\")[0].style, Some("string"))
  assert_eq(st.tokenize_line("close\";")[0].style, Some("string"))
}

///|
test "HXML compiler options and quote continuations" {
  let st = @haxe.HxmlState::new()
  assert_eq(st.tokenize_line("-D feature")[0].style, Some("keyword c"))
  assert_eq(st.tokenize_line("--each")[0].style, Some("keyword a"))
  assert_eq(st.tokenize_line(" -D")[1].style, None)
  assert_eq(st.tokenize_line("'open")[0].style, Some("string"))
  assert_eq(st.tokenize_line("# directive")[0].style, Some("comment"))
  assert_eq(st.tokenize_line("close' 😀")[0].end, 6)
  assert_eq(@haxe.tokenize_hxml("\n").length(), 2)
}

///|
test "configured Haxe documents share their initial names and keep independent parser state" {
  let names = ["outer", "another"]
  let open = @haxe.state_factory(indent_unit=3, local_vars=names, global_vars=[])
  names[1] = "changed"
  let first = open(0)
  let second = open(4)
  ignore(first.tokenize_line("/*"))
  assert_eq(first.tokenize_line("another")[0].style, Some("comment"))
  assert_eq(second.tokenize_line("another")[0].style, Some("variable-2"))
}

///|
test "Haxe checkpoints keep pending indentation decisions independent" {
  let state = @haxe.State::new()
  ignore(state.tokenize_line("foo("))
  let fork : (@haxe.State) -> @haxe.State = @haxe.State::copy
  let checkpoint = fork(state)
  let editor_checkpoint = state.copy_for_editor()
  assert_eq(checkpoint.indent("a"), 2)
  ignore(
    state.read_token("foo(a", 4, 4, sol=false, indentation=() => 0, column=() => {
      4
    }),
  )
  assert_eq(state.indent("a"), 4)
  assert_eq(checkpoint.indent("a"), 2)
  assert_eq(editor_checkpoint.indent("a"), 4)
}
