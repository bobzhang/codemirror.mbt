///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read a UTF-16 token at the cursor. Keyword overrides see the host token text.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1, end => {
    @lexer.token_view(line[:], start, end).to_owned()
  })
}
