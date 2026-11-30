///|
/// Copy the editor state, sharing open context alignment and copying the TL-Verilog indentation stack.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, tlv_indentation_style: self.tlv_indentation_style.copy(), }
}

///|
/// Read a raw token at the host cursor and logical origin.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  origin~ : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let c : Cursor = {
    punc: None,
    word: None,
    line,
    pos,
    start,
    origin,
    column,
    indentation,
  }
  let k = self.read(c)
  (c.pos, k)
}

///|
/// Start a new document with these Verilog/TLV options.
pub fn State::fresh(self : State, base : Int32) -> State {
  initial(self.conf, base)
}

///|
/// Block closing keywords used for electric indentation.
pub fn State::closing_keywords(self : State) -> Array[String] {
  let out = []
  for _, group in self.conf.open_close {
    for word in group.split(";") {
      out.push(word.to_owned())
    }
  }
  out
}
