///|
/// A Python editor state driven by UTF-16 code-unit matchers and live visual columns.
pub struct EditorState {
  priv parser : State
}

///|
/// Copy the current parser state.
pub fn EditorState::copy(self : EditorState) -> EditorState {
  { parser: { ..self.parser, scopes: self.parser.scopes.copy(), }, }
}

///|
/// Read a raw UTF-16 token at the host cursor using its indentation and column.
pub fn EditorState::read_raw(
  self : EditorState,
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
  let style = self.parser.read(stream)
  (stream.pos, style)
}

///|
/// Compute CodeMirror's indentation hint for the current parser state.
pub fn EditorState::indentation(
  self : EditorState,
  text_after : String,
) -> Int32? {
  let state = self.parser
  match state.tokenize {
    Base => ()
    Str(_, _, _) | FmtStr(_, _, _) => return None
    Nested(_, _) => return Some(0)
  }
  let scope = top(state)
  match scope.kind {
    Suite => {
      let closing = !state.dedent &&
        ["else:", "elif ", "except ", "finally:"].any(k => {
          text_after.has_prefix(k)
        })
      Some(scope.offset - (if closing { state.conf.hanging_indent } else { 0 }))
    }
    Bracket(closer, align) => {
      let closing = text_after.get(0) == Some(closer)
      Some(
        match align {
          Some(a) => a - (if closing { 1 } else { 0 })
          None =>
            scope.offset - (if closing { state.conf.hanging_indent } else { 0 })
        },
      )
    }
  }
}
