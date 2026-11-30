///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, pending: self.pending.copy(), }
}

///|
/// Read an observable property of the mode state.
pub fn State::get_property(self : State, key : String) -> Json {
  match key {
    "state" =>
      Json::string(
        match self.phase {
          Start => "start"
          From => "from"
          Arguments => "arguments"
          ArrayForm => "array"
          Expose => "expose"
          Quoted(c) => if c == '\'' { "single" } else { "double" }
        },
      )
    "stack" =>
      Json::array(
        if self.phase is Quoted(_) {
          [Json::string("arguments")]
        } else {
          []
        },
      )
    _ => Json::null()
  }
}
