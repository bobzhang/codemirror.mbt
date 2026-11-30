///|
test "Soy preserves raw negative cursors and registered child callback order" {
  let calls : Array[String] = []
  let conf : @shared.Config[EditorChild] = {
    indent_unit: 2,
    child: kind => {
      calls.push("start " + kind)
      let mode = @mode.Mode::stateless(kind, s => {
        let visible = s.string
        s.skip_to_end()
        Some(visible)
      })
      { mode, state: @mode.start_state(mode), }
    },
    indent: (_, _, _) => {
      calls.push("indent")
      Some(Some(0))
    },
  }
  let editor : Editor = { state: @shared.Model::new(conf), previous: None, }
  let first = @mode.StringStream::new("<i>x</i>".repeat(256))
  let second = @mode.StringStream::new("<i>x</i>".repeat(256))
  let memo = editor.lookahead(first)
  assert_true(physical_equal(memo, editor.lookahead(first)))
  assert_false(physical_equal(memo, editor.lookahead(second)))
  let second_memo = editor.lookahead(second)
  second.string = "x".repeat(second.string.length())
  assert_false(physical_equal(second_memo, editor.lookahead(second)))
  let st : &@mode.ModeState = editor
  let raw = @mode.StringStream::new("a{")
  raw.pos = -3
  raw.start = -3
  assert_eq(st.token(raw), Some(""))
  assert_eq(raw.pos, 0)
  let inherited = @mode.StringStream::new("ab{")
  inherited.start = -2
  inherited.pos = -2
  assert_eq(st.token(inherited), Some("ab"))
  assert_eq(inherited.pos, 2)
  let line = @mode.StringStream::new("{template .card kind=\"js\"}")
  while !line.eol() {
    line.start = line.pos
    ignore(st.token(line))
    assert_true(line.pos > line.start)
  }
  assert_eq(calls, ["start html", "indent", "start js"])
}

///|
test "choosing a content kind on a copied partial tag preserves the original scope" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("soy"))
  let st = @mode.start_state(m)
  fn scan(st : &@mode.ModeState, line : String) -> Unit raise {
    let stream = @mode.StringStream::new(line)
    while !stream.eol() {
      stream.start = stream.pos
      ignore(st.token(stream))
      assert_true(stream.pos > stream.start)
    }
  }
  scan(st, "{template .x")
  let copied = st.copy()
  scan(copied, " kind=\"js\"}")
  scan(st, "}")
  scan(st, "{/template}")
  scan(st, "<p>hello</p>")
  scan(copied, "let x=1;")
}
