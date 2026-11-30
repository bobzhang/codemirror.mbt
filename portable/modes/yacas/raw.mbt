///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, scopes: self.scopes.copy(), }
}

///|
/// Read a raw single-unit token at a UTF-16 offset.
pub fn State::read_raw(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1)
}

///|
/// Return an indentation hint from the current bracket scopes.
pub fn State::indent(
  self : State,
  text_after : String,
  unit~ : Int32,
) -> Int32? {
  guard self.phase is Base else { return None }
  let delta = if text_after is ("]" | "];" | "}" | "};" | ");") {
    -1
  } else {
    0
  }
  Some((self.scopes.length() + delta) * unit)
}
