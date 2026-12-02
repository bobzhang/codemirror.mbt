///|
fn pos(line : Int32, ch : Int32) -> @selection.Pos {
  @selection.Pos::new(line, ch)
}

///|
fn styles(session : @headless.Session, line : Int32) -> Array[String?] {
  session.line_spans(line).unwrap().map(s => s.style)
}

///|
test "lines are served only once highlighted, within the line budget" {
  let session = @headless.Session::new(
    "package main\nfunc f() {}\nvar x = 1\n",
    mode=@mode.ModeSpec::new("go"),
  )
  assert_eq(session.line_spans(0), None)
  assert_eq(session.highlight_to(4, max_lines=2), [0, 1])
  assert_eq(session.highlighted_to(), 2)
  assert_true(session.line_spans(1) is Some(_))
  assert_eq(session.line_spans(2), None)
  assert_eq(session.highlight_to(4, max_lines=0), [])
  assert_eq(session.highlight_to(100), [2, 3])
  assert_eq(session.line_spans(3), Some([]))
  assert_eq(session.line_spans(4), None)
  assert_eq(session.line_spans(-1), None)
  // Nothing left to do.
  assert_eq(session.highlight_to(100), [])
}

///|
test "edits, undo and redo restyle from the changed line" {
  let session = @headless.Session::new(
    "a := 1\nb := 2\nc := 3",
    mode=@mode.ModeSpec::new("go"),
  )
  let doc = session.doc()
  ignore(session.highlight_to(3))
  doc.replace_range("/*", pos(0, 0))
  assert_eq(session.highlighted_to(), 0)
  assert_eq(session.highlight_to(3), [0, 1, 2])
  assert_eq(styles(session, 2), [Some("comment")])
  doc.undo()
  ignore(session.highlight_to(3))
  assert_eq(styles(session, 2)[0], Some("variable"))
  doc.redo()
  ignore(session.highlight_to(3))
  assert_eq(styles(session, 1), [Some("comment")])
  assert_eq(doc.get_value(), "/*a := 1\nb := 2\nc := 3")
}

///|
test "selections and marks work on the session's document" {
  let session = @headless.Session::new(
    "x := 1\ny := 2",
    mode=@mode.ModeSpec::new("go"),
  )
  let doc = session.doc()
  doc.set_selection(pos(0, 0), head=pos(1, 1))
  assert_eq(doc.get_selection(), "x := 1\ny")
  let mark = doc.mark_text(pos(0, 2), pos(1, 1))
  doc.replace_range("// ", pos(0, 0))
  let (from, to) = mark.find().unwrap()
  assert_eq((from.line, from.ch, to.line, to.ch), (0, 5, 1, 1))
  mark.clear()
  assert_true(mark.find() is None)
}

///|
test "set_mode switches the mode and discards cached styles" {
  let session = @headless.Session::new("main = do\n  -- note")
  ignore(session.highlight_to(2))
  assert_eq(styles(session, 0), [None])
  session.set_mode(@mode.ModeSpec::new("text/x-haskell"))
  assert_eq(session.highlighted_to(), 0)
  assert_eq(session.line_spans(0), None)
  ignore(session.highlight_to(2))
  assert_eq(styles(session, 1), [None, Some("comment")])
  // An unknown mode name highlights as plain text.
  session.set_mode(@mode.ModeSpec::new("no-such-mode"))
  ignore(session.highlight_to(2))
  assert_eq(styles(session, 1), [None])
}

///|
test "sessions are independent" {
  let go = @headless.Session::new("/* open", mode=@mode.ModeSpec::new("go"))
  let hs = @headless.Session::new(
    "{- open",
    mode=@mode.ModeSpec::new("haskell"),
  )
  ignore(go.highlight_to(1))
  ignore(hs.highlight_to(1))
  go.doc().replace_range("x", pos(0, 0))
  assert_eq(go.highlighted_to(), 0)
  assert_eq(hs.highlighted_to(), 1)
  assert_eq(styles(hs, 0), [Some("comment")])
  go.dispose()
  hs.dispose()
}

///|
test "a host makes modes available by linking their packages" {
  // Linking a mode package registers its mode at start-up; registering
  // again is harmless.
  @go.register()
  @haskell.register()
  for name in ["go", "text/x-go", "haskell", "text/x-haskell"] {
    let session = @headless.Session::new("x", mode=@mode.ModeSpec::new(name))
    assert_true(session.doc().get_mode().name != "null", msg=name)
  }
}

///|
test "a tokenizer that switches the mode mid-slice leaves a clean restart" {
  let target : Ref[@headless.Session?] = { val: None, }
  let switched : Ref[Bool] = { val: false, }
  @mode.define_mode("switching-test", (_, _) => {
    @mode.Mode::stateless("switching-test", stream => {
      if !switched.val {
        switched.val = true
        target.val.unwrap().set_mode(@mode.ModeSpec::new("go"))
      }
      stream.skip_to_end()
      Some("old")
    })
  })
  let session = @headless.Session::new(
    "x := 1\ny := 2",
    mode=@mode.ModeSpec::new("switching-test"),
  )
  target.val = Some(session)
  assert_eq(session.highlight_to(2), [])
  assert_eq(session.highlighted_to(), 0)
  assert_eq(session.line_spans(0), None)
  assert_eq(session.highlight_to(2), [0, 1])
  assert_eq(styles(session, 0)[0], Some("variable"))
}
