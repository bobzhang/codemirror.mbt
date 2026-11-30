///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Start with the host's configured vocabulary and string rules.
pub fn State::with_options(
  get : (String) -> Json?,
  multi_line_strings~ : Bool,
) -> State {
  {
    conf: @ttcn_vocab.Config::new(classes, get, multi_line_strings),
    phase: Base,
  }
}

///|
/// MIME specifications and their serialized vocabularies.
pub fn mime_options() -> Iter[(String, String)] {
  mime_specs.iter()
}
