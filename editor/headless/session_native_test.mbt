// Deferred events, which a native or Wasm-GC host delivers with
// `@model.run_deferred_tasks()` (on JavaScript a timer delivers them).

///|
test "change events arrive in order when the host drains them" {
  let session = @headless.Session::new("a\nb", mode=@mode.ModeSpec::new("go"))
  let doc = session.doc()
  let log = []
  ignore(
    doc.on("change", args => {
      for a in args {
        if a is Change(c) {
          log.push(c.text().join("|"))
        }
      }
    }),
  )
  doc.replace_range("1", pos(0, 0))
  doc.replace_range("2", pos(1, 0))
  assert_eq(log, [])
  @model.run_deferred_tasks()
  assert_eq(log, ["1", "2"])
}

///|
test "a listener's own edit is delivered after the edits before it" {
  let session = @headless.Session::new("ab", mode=@mode.ModeSpec::new("go"))
  let doc = session.doc()
  let log = []
  ignore(
    doc.on("change", args => {
      for a in args {
        if a is Change(c) {
          let text = c.text().join("|")
          log.push(text)
          if text == "x" {
            doc.replace_range("y", pos(0, 0))
            // A drain from inside a listener leaves the work to the outer one.
            @model.run_deferred_tasks()
          }
        }
      }
    }),
  )
  doc.replace_range("x", pos(0, 0))
  doc.replace_range("z", pos(0, 0))
  @model.run_deferred_tasks()
  assert_eq(log, ["x", "z", "y"])
  assert_eq(doc.get_value(), "yzxab")
  session.dispose()
}

///|
test "line events wait for the drain too" {
  let session = @headless.Session::new(
    "one\ntwo",
    mode=@mode.ModeSpec::new("go"),
  )
  let doc = session.doc()
  let line = doc.get_line_handle(1).unwrap()
  let deleted = []
  ignore(line.on("delete", _ => deleted.push(true)))
  doc.replace_range("", pos(0, 3), to=pos(1, 3))
  assert_eq(deleted, [])
  @model.run_deferred_tasks()
  assert_eq(deleted, [true])
}
