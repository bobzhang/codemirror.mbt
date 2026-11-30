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
/// Read the editor’s mutable, possibly clipped stream. Each callback observes
/// its current text and token start. Immutable lines use tokenize_line, which
/// reuses failed prefix lookahead for the duration of the line.
#cfg(target="js")
pub fn State::read_raw_for_editor(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, None)
}
