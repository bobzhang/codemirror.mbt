// ASCII armor (PGP) mode (port of mode/asciiarmor/asciiarmor.js).

///|
using @js {type RegExp}

///|
let non_ws_re : RegExp = RegExp::new("^\\s*\\S")

///|
fn error_if_not_empty(stream : @mode.StringStream) -> String? {
  let non_ws = stream.matches(non_ws_re)
  stream.skip_to_end()
  if non_ws {
    Some("error")
  } else {
    None
  }
}

///|
let begin_re : RegExp = RegExp::new("^-----BEGIN (.*)?-----\\s*$")

///|
let end_re : RegExp = RegExp::new("^-----END (.*)?-----\\s*$")

///|
let header_re : RegExp = RegExp::new("^\\w+:")

///|
let body_re : RegExp = RegExp::new("[A-Za-z0-9+\\/=]")

///|
priv struct ArmorState {
  mut state : String
  mut type_ : String?
}

///|
impl @mode.ModeState for ArmorState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for ArmorState with fn token(self, stream) {
  let state = self
  match state.state {
    "top" => {
      if stream.sol() {
        match stream.match_re(begin_re) {
          Some(m) => {
            state.state = "headers"
            state.type_ = m.group(1)
            return Some("tag")
          }
          None => ()
        }
      }
      error_if_not_empty(stream)
    }
    "headers" =>
      if stream.sol() && stream.matches(header_re) {
        state.state = "header"
        Some("atom")
      } else {
        let result = error_if_not_empty(stream)
        if result is Some(_) {
          state.state = "body"
        }
        result
      }
    "header" => {
      stream.skip_to_end()
      state.state = "headers"
      Some("string")
    }
    "body" => {
      if stream.sol() {
        match stream.match_re(end_re) {
          Some(m) => {
            if m.group(1) != state.type_ {
              return Some("error")
            }
            state.state = "end"
            return Some("tag")
          }
          None => ()
        }
      }
      if stream.eat_while_re(body_re) {
        None
      } else {
        ignore(stream.next())
        Some("error")
      }
    }
    "end" => error_if_not_empty(stream)
    _ => None
  }
}

///|
impl @mode.ModeState for ArmorState with fn blank_line(self) {
  if self.state == "headers" {
    self.state = "body"
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asciiarmor", (_, _) => {
    @mode.Mode::new("asciiarmor", _ => {
      let st : ArmorState = { state: "top", type_: None, }
      st
    })
  })
  for
    mime in [
      "application/pgp", "application/pgp-encrypted", "application/pgp-keys", "application/pgp-signature",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("asciiarmor"))
  }
}

///|
fn init {
  register()
}
