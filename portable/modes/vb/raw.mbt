///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Words in the order used for completions.
pub fn hint_words() -> Iter[String] {
  opening_keywords
  .iter()
  .concat(middle_keywords.iter())
  .concat(end_keywords.iter())
  .concat(operator_keywords.iter())
  .concat(common_keywords.iter())
  .concat(common_types.iter())
}
