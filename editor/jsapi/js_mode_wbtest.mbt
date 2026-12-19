// A MoonBit mode handed to JavaScript and back keeps its richer answer.

///|
priv struct Answers {
  column : Int32
}

///|
impl @mode.ModeState for Answers with fn copy(self) {
  self
}

///|
impl @mode.ModeState for Answers with fn token(_, stream) {
  stream.skip_to_end()
  None
}

///|
impl @mode.ModeState for Answers with fn indent(self, _, _) {
  Some(self.column)
}

///|
impl @mode.ModeState for Answers with fn indent_decision(self, _, _, tab_size) {
  Some(Column(self.column + tab_size))
}

///|
test "a MoonBit mode's facade, wrapped again, keeps decisions and exactness" {
  let mode = @mode.Mode::new(
    "answers",
    _ => { column: 3, },
    has_indent=true,
    exact_indent=true,
  )
  let facade = mode_to_js(mode)
  // A factory returning the facade is wrapped afresh.
  let again = mode_of_js(facade, fresh=true)
  assert_true(again.exact_indent)
  let state = @mode.start_state(again)
  assert_eq(state.indent_decision("x", "x", 4), Some(Column(7)))
  assert_eq(state.indent("x", "x"), Some(3))
  // JavaScript replacing `indent` takes over: the plain answer only.
  facade.set("indent", facade.get("startState"))
  let replaced = mode_of_js(facade, fresh=true)
  assert_false(replaced.exact_indent)
  assert_eq(@mode.start_state(replaced).indent_decision("x", "x", 4), None)
}

///|
test "a JavaScript mode's blankLine decides on its own" {
  let plain = @mode.Mode::new("answers", _ => { column: 3, })
  let facade = mode_to_js(plain)
  let state = @mode.start_state(mode_of_js(facade, fresh=true))
  let stream = @mode.StringStream::new("")
  // The facade has a blankLine, which handles the line.
  assert_eq(state.blank_line_in(stream), Handled(None))
  facade.set("blankLine", @js.JsVal::undefined())
  let state = @mode.start_state(mode_of_js(facade, fresh=true))
  assert_eq(state.blank_line_in(stream), Unhandled)
}
