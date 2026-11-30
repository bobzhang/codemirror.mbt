///|
/// Copy the editor state, sharing pending indentation in its open contexts.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Most recent token retained for editor completion.
pub fn State::last_token(self : State) -> String? {
  self.last_token
}

///|
/// Words in the order used for completions.
pub fn hint_words() -> Iter[String] {
  atoms.iter().concat(special_forms.iter()).concat(core_symbols.iter())
}
