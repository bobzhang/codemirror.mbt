///|
/// Copy the editor state, sharing scope alignment and the style of an open string.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Read a raw token at the host cursor and logical origin.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  origin~ : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let stream : Cursor = {
    line,
    pos,
    start,
    line_start: origin,
    width: _ => 1,
    slice: (a, b) => @lexer.token_view(line[:], a, b).to_owned(),
    column: _ => column(),
    indentation,
  }
  let style = self.read(stream)
  (stream.pos, style)
}
