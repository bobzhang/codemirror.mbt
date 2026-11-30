///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
