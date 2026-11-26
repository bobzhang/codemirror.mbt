// Asterisk dialplan mode (port of mode/asterisk/asterisk.js).

///|
using @js {type RegExp}

///|
let atoms : Array[String] = ["exten", "same", "include", "ignorepat", "switch"]

///|
let dpcmd : Array[String] = ["#include", "#exec"]

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let non_space_re : RegExp = RegExp::new("[^\\s]")

///|
let arrow_re : RegExp = RegExp::new("^=>?$")

///|
let non_comma_re : RegExp = RegExp::new("[^,]")

///|
let comma_re : RegExp = RegExp::new(",")

///|
priv struct AsteriskState {
  mut block_comment : Bool
  mut exten_start : Bool
  mut exten_same : Bool
  mut exten_include : Bool
  mut exten_exten : Bool
  mut exten_priority : Bool
  mut exten_application : Bool
}

///|
fn basic_token(stream : @mode.StringStream, state : AsteriskState) -> String? {
  let ch = stream.next().unwrap_or("")
  // comment
  if state.block_comment {
    if ch == "-" && stream.match_str("-;") {
      state.block_comment = false
    } else if stream.skip_to("--;") {
      ignore(stream.next())
      ignore(stream.next())
      ignore(stream.next())
      state.block_comment = false
    } else {
      stream.skip_to_end()
    }
    return Some("comment")
  }
  if ch == ";" {
    if stream.match_str("--") {
      if !stream.match_str("-", consume=false) {
        // Except ;--- is not a block comment
        state.block_comment = true
        return Some("comment")
      }
    }
    stream.skip_to_end()
    return Some("comment")
  }
  // context
  if ch == "[" {
    ignore(stream.skip_to("]"))
    ignore(stream.eat("]"))
    return Some("header")
  }
  // string
  if ch == "\"" {
    ignore(stream.skip_to("\""))
    return Some("string")
  }
  if ch == "'" {
    ignore(stream.skip_to("'"))
    return Some("string-2")
  }
  // dialplan commands
  if ch == "#" {
    ignore(stream.eat_while_re(word_re))
    if dpcmd.contains(stream.current()) {
      stream.skip_to_end()
      return Some("strong")
    }
  }
  // application args
  if ch == "$" {
    if stream.peek() == Some("{") {
      ignore(stream.skip_to("}"))
      ignore(stream.eat("}"))
      return Some("variable-3")
    }
  }
  // extension
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  if atoms.contains(cur) {
    state.exten_start = true
    match cur {
      "same" => state.exten_same = true
      "include" | "switch" | "ignorepat" => state.exten_include = true
      _ => ()
    }
    return Some("atom")
  }
  None
}

///|
impl @mode.ModeState for AsteriskState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for AsteriskState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  if state.exten_start {
    // extension started
    ignore(stream.eat_while_re(non_space_re))
    if arrow_re.matches(stream.current()) {
      state.exten_exten = true
      state.exten_start = false
      return Some("strong")
    } else {
      state.exten_start = false
      stream.skip_to_end()
      return Some("error")
    }
  } else if state.exten_exten {
    // set exten and priority
    state.exten_exten = false
    state.exten_priority = true
    ignore(stream.eat_while_re(non_comma_re))
    if state.exten_include {
      stream.skip_to_end()
      state.exten_priority = false
      state.exten_include = false
    }
    if state.exten_same {
      state.exten_priority = false
      state.exten_same = false
      state.exten_application = true
    }
    return Some("tag")
  } else if state.exten_priority {
    state.exten_priority = false
    state.exten_application = true
    ignore(stream.next()) // get comma
    if state.exten_same {
      return None
    }
    ignore(stream.eat_while_re(non_comma_re))
    return Some("number")
  } else if state.exten_application {
    ignore(stream.eat_while_re(comma_re))
    if stream.current() == "," {
      return None
    }
    ignore(stream.eat_while_re(word_re))
    let cur = @js.to_lower(stream.current())
    state.exten_application = false
    if apps.contains(cur) {
      return Some("def strong")
    }
  } else {
    return basic_token(stream, state)
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asterisk", (_, _) => {
    @mode.Mode::new(
      "asterisk",
      _ => {
        let st : AsteriskState = {
          block_comment: false,
          exten_start: false,
          exten_same: false,
          exten_include: false,
          exten_exten: false,
          exten_priority: false,
          exten_application: false,
        }
        st
      },
      block_comment_start=";--",
      block_comment_end="--;",
      line_comment=";",
    )
  })
  @mode.define_mime("text/x-asterisk", @mode.ModeSpec::new("asterisk"))
}

///|
fn init {
  register()
}
