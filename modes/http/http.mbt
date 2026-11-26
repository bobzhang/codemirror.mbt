// HTTP mode (port of mode/http/http.js).

///|
using @js {type RegExp}

///|
priv enum Cur {
  Start
  ResponseStatusCode
  ResponseStatusText
  RequestPath
  RequestProtocol
  Header
  Body
}

///|
priv struct HttpState {
  mut cur : Cur
}

///|
fn fail_first_line(stream : @mode.StringStream, state : HttpState) -> String? {
  stream.skip_to_end()
  state.cur = Header
  Some("error")
}

///|
let http_version_re : RegExp = RegExp::new("^HTTP\\/\\d\\.\\d")

///|
let method_re : RegExp = RegExp::new("^[A-Z]+")

///|
let blank_re : RegExp = RegExp::new("[ \\t]")

///|
let digits_re : RegExp = RegExp::new("^\\d+")

///|
let non_space_re : RegExp = RegExp::new("\\S")

///|
let protocol_re : RegExp = RegExp::new("^HTTP\\/\\d\\.\\d$")

///|
let header_name_re : RegExp = RegExp::new("^.*?:")

///|
impl @mode.ModeState for HttpState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for HttpState with fn token(self, stream) {
  let state = self
  match state.cur {
    Header | Body => ()
    _ => if stream.eat_space() { return None }
  }
  match state.cur {
    Start =>
      if stream.matches(http_version_re) {
        state.cur = ResponseStatusCode
        Some("keyword")
      } else if stream.matches(method_re) &&
        blank_re.matches(stream.peek().unwrap_or("undefined")) {
        state.cur = RequestPath
        Some("keyword")
      } else {
        fail_first_line(stream, state)
      }
    ResponseStatusCode =>
      match stream.match_re(digits_re) {
        None => fail_first_line(stream, state)
        Some(code) => {
          state.cur = ResponseStatusText
          let mut status = 0.0
          for c in code.text() {
            status = status * 10.0 + (c.to_int() - '0'.to_int()).to_double()
          }
          Some(
            if status >= 100.0 && status < 200.0 {
              "positive informational"
            } else if status >= 200.0 && status < 300.0 {
              "positive success"
            } else if status >= 300.0 && status < 400.0 {
              "positive redirect"
            } else if status >= 400.0 && status < 500.0 {
              "negative client-error"
            } else if status >= 500.0 && status < 600.0 {
              "negative server-error"
            } else {
              "error"
            },
          )
        }
      }
    ResponseStatusText => {
      stream.skip_to_end()
      state.cur = Header
      None
    }
    RequestPath => {
      ignore(stream.eat_while_re(non_space_re))
      state.cur = RequestProtocol
      Some("string-2")
    }
    RequestProtocol =>
      if stream.matches(protocol_re) {
        state.cur = Header
        Some("keyword")
      } else {
        fail_first_line(stream, state)
      }
    Header =>
      if stream.sol() && stream.eat_re(blank_re) is None {
        if stream.matches(header_name_re) {
          Some("atom")
        } else {
          stream.skip_to_end()
          Some("error")
        }
      } else {
        stream.skip_to_end()
        Some("string")
      }
    Body => {
      stream.skip_to_end()
      None
    }
  }
}

///|
impl @mode.ModeState for HttpState with fn blank_line(self) {
  self.cur = Body
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("http", (_, _) => {
    @mode.Mode::new("http", _ => {
      let st : HttpState = { cur: Start, }
      st
    })
  })
  @mode.define_mime("message/http", @mode.ModeSpec::new("http"))
}

///|
fn init {
  register()
}
