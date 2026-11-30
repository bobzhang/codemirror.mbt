///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read a UTF-16 token at the cursor. In the text passed to keyword overrides,
/// replace a surrogate cut by a token boundary with U+FFFD.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1, end => {
    @lexer.token_text(line[:], start, end)
  })
}
