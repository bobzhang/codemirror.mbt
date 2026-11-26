// MUMPS mode (port of mode/mumps/mumps.js).

///|
let number_re : @js.RegExp = @js.RegExp::new(
  "^[-+]?\\d+(\\.\\d+)?([eE][-+]?\\d+)?",
)

///|
let word_re : @js.RegExp = @js.RegExp::new("[\\w%]")

///|
priv struct MumpsState {
  mut label : Bool
  /// >0 => command, 0 => argument, <0 => command post-conditional
  mut command_mode : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : MumpsState) -> String? {
  if stream.sol() {
    state.label = true
    state.command_mode = 0
  }
  let ch = stream.peek()
  let c = ch.unwrap_or("undefined")
  if ch == Some(" ") || ch == Some("\t") {
    // Pre-process <space>
    state.label = false
    if state.command_mode == 0 {
      state.command_mode = 1
    } else if state.command_mode < 0 || state.command_mode == 2 {
      state.command_mode = 0
    }
  } else if ch != Some(".") && state.command_mode > 0 {
    if ch == Some(":") {
      state.command_mode = -1 // SIS - Command post-conditional
    } else {
      state.command_mode = 2
    }
  }
  // Do not color parameter list as line tag
  if ch == Some("(") || ch == Some("\t") {
    state.label = false
  }
  // MUMPS comment starts with ";"
  if ch == Some(";") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Number Literals
  if stream.matches(number_re) {
    return Some("number")
  }
  // Handle Strings
  if ch == Some("\"") {
    if stream.skip_to("\"") {
      ignore(stream.next())
      return Some("string")
    } else {
      stream.skip_to_end()
      return Some("error")
    }
  }
  // Handle operators and Delimiters
  if stream.matches(double_operators) || stream.matches(single_operators) {
    return Some("operator")
  }
  // Prevents leading "." in DO block from falling through to error
  if stream.matches(single_delimiters) {
    return None
  }
  if brackets.matches(c) {
    ignore(stream.next())
    return Some("bracket")
  }
  if state.command_mode > 0 && stream.matches(command) {
    return Some("variable-2")
  }
  if stream.matches(intrinsic_funcs) {
    return Some("builtin")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  // Detect dollar-sign when not a documented intrinsic function
  // "^" may introduce a GVN or SSVN - Color same as function
  if ch == Some("$") || ch == Some("^") {
    ignore(stream.next())
    return Some("builtin")
  }
  // MUMPS Indirection
  if ch == Some("@") {
    ignore(stream.next())
    return Some("string-2")
  }
  if word_re.matches(c) {
    ignore(stream.eat_while_re(word_re))
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  Some("error")
}

///|
impl @mode.ModeState for MumpsState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MumpsState with fn token(self, stream) {
  let style = token_base(stream, self)
  if self.label {
    Some("tag")
  } else {
    style
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mumps", (_, _) => {
    @mode.Mode::new("mumps", _ => {
      let st : MumpsState = { label: false, command_mode: 0, }
      st
    })
  })
  @mode.define_mime("text/x-mumps", @mode.ModeSpec::new("mumps"))
}

///|
fn init {
  register()
}
