///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, indent_stack: self.indent_stack.copy(), }
}

///|
/// Read an observable property of the mode state.
pub fn State::get_property(self : State, key : String) -> Json {
  match key {
    "state" => Json::string(if self.comment { "comment" } else { "start" })
    "stack" => Json::array([])
    "indent" =>
      Json::array(self.indent_stack.map(n => Json::number(n.to_double())))
    _ => Json::null()
  }
}
