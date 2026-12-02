// The shared cases in go_test.mbt run through both drivers on every target:
// the editor adapter (a `@mode.ModeState` over a `StringStream`) and the
// language module's standalone state.

///|
priv struct Both {
  editor : &@mode.ModeState
  standalone : @go.State
}

///|
fn go_state() -> Both {
  { editor: editor_go_state(), standalone: standalone_go_state(), }
}

///|
fn check_line(
  state : Both,
  line : String,
  indent : Int32?,
  tokens : Array[(Int32, Int32, String, String?)],
) -> Unit raise {
  check_editor_line(state.editor, line, indent, tokens)
  check_standalone_line(state.standalone, line, indent, tokens)
}
