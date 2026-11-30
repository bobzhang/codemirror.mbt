///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw UTF-16 token with the host's token start.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, _ => 1)
}

///|
/// Words in the order used for completions.
pub fn hint_words() -> Iter[String] {
  builtin_array
  .iter()
  .concat(type_array.iter())
  .concat(keyword_array.iter())
  .concat(atom_array.iter())
}
