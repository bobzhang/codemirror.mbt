///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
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
) -> (Int32, String?) {
  let c : Cursor = { string: line, start, pos, origin, }
  let style = run(self.tokenize, c, self)
  (c.pos, style)
}
