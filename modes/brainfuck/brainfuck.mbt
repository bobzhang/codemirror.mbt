// Brainfuck mode (port of mode/brainfuck/brainfuck.js).

///|
priv struct BfState {
  mut comment_line : Bool
  mut left : Int32
  mut right : Int32
  mut comment_loop : Bool
}

///|
impl @mode.ModeState for BfState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for BfState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  if stream.sol() {
    state.comment_line = false
  }
  let ch = stream.next().unwrap_or("")
  if ch != "" && @js.str_index_of("><+-.,[]", ch, 0) != -1 {
    if state.comment_line {
      if stream.eol() {
        state.comment_line = false
      }
      return Some("comment")
    }
    if ch == "]" || ch == "[" {
      if ch == "[" {
        state.left += 1
      } else {
        state.right += 1
      }
      return Some("bracket")
    } else if ch == "+" || ch == "-" {
      return Some("keyword")
    } else if ch == "<" || ch == ">" {
      return Some("atom")
    } else if ch == "." || ch == "," {
      return Some("def")
    }
  } else {
    state.comment_line = true
    if stream.eol() {
      state.comment_line = false
    }
    return Some("comment")
  }
  if stream.eol() {
    state.comment_line = false
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("brainfuck", (_, _) => {
    @mode.Mode::new("brainfuck", _ => {
      let st : BfState = {
        comment_line: false,
        left: 0,
        right: 0,
        comment_loop: false,
      }
      st
    })
  })
  @mode.define_mime("text/x-brainfuck", @mode.ModeSpec::new("brainfuck"))
}

///|
fn init {
  register()
}
