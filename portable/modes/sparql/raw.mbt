///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Whether the current token starts outside an RDF string literal.
pub fn State::outside_literal(self : State) -> Bool {
  self.quote is None
}

///|
/// Read a raw RDF token using the enclosing mode's UTF-16 token start.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, None)
}
