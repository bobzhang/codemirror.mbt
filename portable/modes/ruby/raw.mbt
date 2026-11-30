///|
/// Copy the editor tokenizer stack. Pending one-token interpolations keep
/// the original shared flag, as they do in CodeMirror’s Ruby mode.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, tokenize: self.tokenize.copy(), }
}

///|
/// Read one raw token with the host's current start, cursor and layout.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let input : Input = {
    physical: line[:],
    line,
    pos,
    start,
    line_start,
    punc: None,
  }
  let style = self.read_token(input, indentation, column)
  (input.pos, style)
}

///|
/// Read a CodeMirror mode-state property without exposing the parser stack.
pub fn State::get_property(self : State, key : String) -> Json {
  match key {
    // Only the depth of the tokenizer stack is observable from outside.
    "tokenize" => Json::array(self.tokenize.map(_ => Json::string("tokenize")))
    "indented" => Json::number(self.indented.to_double())
    "continuedLine" => Json::boolean(self.continued_line)
    "varList" => Json::boolean(self.var_list)
    // Whether `context.prev` is set (read by the slim mode).
    "context.prev" => Json::boolean(self.context.prev is Some(_))
    "lastTok" =>
      match self.last_tok {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
/// Ruby keywords in completion order.
pub fn hint_words() -> Iter[String] {
  keyword_list.iter()
}
