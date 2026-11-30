///|
/// Copy the editor state, sharing pending alignment in its open contexts.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}
