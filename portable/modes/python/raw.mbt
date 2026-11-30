///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, scopes: self.scopes.copy(), }
}

///|
/// Read a raw UTF-16 token at the host cursor using its indentation and column.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let stream : Stream = {
    line,
    pos,
    start,
    line_start,
    width: _ => 1,
    slice: (a, b) => @lexer.token_view(line[:], a, b).to_owned(),
    indentation,
    column: Some(column),
  }
  let style = self.read(stream)
  (stream.pos, style)
}

///|
/// Compute CodeMirror's indentation hint for the current parser state.
pub fn State::indentation(self : State, text_after : String) -> Int32? {
  match self.tokenize {
    Base => ()
    Str(_, _, _) | FmtStr(_, _, _) => return None
    Nested(_, _) => return Some(0)
  }
  let scope = top(self)
  match scope.kind {
    Suite => {
      let closing = !self.dedent &&
        ["else:", "elif ", "except ", "finally:"].any(k => {
          text_after.has_prefix(k)
        })
      Some(scope.offset - (if closing { self.conf.hanging_indent } else { 0 }))
    }
    Bracket(closer, align) => {
      let closing = text_after.get(0) == Some(closer)
      Some(
        match align {
          Some(a) => a - (if closing { 1 } else { 0 })
          None =>
            scope.offset - (if closing { self.conf.hanging_indent } else { 0 })
        },
      )
    }
  }
}
