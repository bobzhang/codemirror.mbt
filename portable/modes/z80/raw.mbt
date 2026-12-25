///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Start a Z80 or eZ80 assembly line in opcode context.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(ez80~ : Bool = false) -> State {
  { ez80, context: Initial, }
}

///|
/// Read one raw UTF-16 token using the logical opcode column.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  sol~ : Bool,
  first_column~ : Bool,
  indented~ : () -> Bool,
) -> (Int32, String?) {
  self.read_token(
    line,
    pos,
    sol,
    first_column,
    indented,
    end => @lexer.token_view(line[:], start, end).to_owned(),
    _ => 1,
  )
}
