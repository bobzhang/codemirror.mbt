// TOML mode (port of mode/toml/toml.js).

///|
using @js {type RegExp}

///|
priv struct TomlState {
  mut in_string : Bool
  mut string_type : String
  mut lhs : Bool
  mut in_array : Int32
}

///|
let string_chunk_re : RegExp = RegExp::new("^.[^\\\\\\\"\\']*")

///|
let date_re : RegExp = RegExp::new("^\\d\\d\\d\\d[\\d\\-\\:\\.T]*Z")

///|
let number_re : RegExp = RegExp::new("^\\-?\\d+(?:\\.\\d+)?")

///|
impl @mode.ModeState for TomlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TomlState with fn token(self, stream) {
  let state = self
  //check for state changes
  if !state.in_string &&
    (stream.peek() == Some("\"") || stream.peek() == Some("'")) {
    state.string_type = stream.peek().unwrap()
    ignore(stream.next()) // Skip quote
    state.in_string = true // Update state
  }
  if stream.sol() && state.in_array == 0 {
    state.lhs = true
  }
  //return state
  if state.in_string {
    while state.in_string && !stream.eol() {
      if stream.peek() == Some(state.string_type) {
        ignore(stream.next()) // Skip quote
        state.in_string = false // Clear flag
      } else if stream.peek() == Some("\\") {
        ignore(stream.next())
        ignore(stream.next())
      } else {
        ignore(stream.match_re(string_chunk_re))
      }
    }
    Some(if state.lhs { "property string" } else { "string" }) // Token style
  } else if state.in_array != 0 && stream.peek() == Some("]") {
    ignore(stream.next())
    state.in_array -= 1
    Some("bracket")
  } else if state.lhs && stream.peek() == Some("[") && stream.skip_to("]") {
    ignore(stream.next()) //skip closing ]
    // array of objects has an extra open & close []
    if stream.peek() == Some("]") {
      ignore(stream.next())
    }
    Some("atom")
  } else if stream.peek() == Some("#") {
    stream.skip_to_end()
    Some("comment")
  } else if stream.eat_space() {
    None
  } else if state.lhs && stream.eat_while_fn(c => c != "=" && c != " ") {
    Some("property")
  } else if state.lhs && stream.peek() == Some("=") {
    ignore(stream.next())
    state.lhs = false
    None
  } else if !state.lhs && stream.matches(date_re) {
    Some("atom") //date
  } else if !state.lhs &&
    (stream.match_str("true") || stream.match_str("false")) {
    Some("atom")
  } else if !state.lhs && stream.peek() == Some("[") {
    state.in_array += 1
    ignore(stream.next())
    Some("bracket")
  } else if !state.lhs && stream.matches(number_re) {
    Some("number")
  } else {
    if !stream.eat_space() {
      ignore(stream.next())
    }
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("toml", (_, _) => {
    @mode.Mode::new("toml", _ => {
      let st : TomlState = {
        in_string: false,
        string_type: "",
        lhs: true,
        in_array: 0,
      }
      st
    })
  })
  @mode.define_mime("text/x-toml", @mode.ModeSpec::new("toml"))
}

///|
fn init {
  register()
}
