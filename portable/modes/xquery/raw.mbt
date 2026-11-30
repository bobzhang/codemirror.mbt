///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, stack: self.stack.copy(), }
}

///|
/// Read a raw token. The host may reuse verified quote boundaries across calls.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  quote_end~ : (UInt16, Int32) -> Int32?,
) -> (Int32, String?) {
  let c : Cursor = { line, start, pos, quote_end, }
  let style = self.read(c)
  (c.pos, style)
}
