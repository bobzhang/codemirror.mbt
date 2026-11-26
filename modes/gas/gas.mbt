// GNU assembler mode (port of mode/gas/gas.js).

///|
using @js {type RegExp}

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let hex_re : RegExp = RegExp::new("[0-9a-fA-F]")

///|
priv struct Conf {
  directives : Map[String, String]
  registers : Map[String, String]
  line_comment : String
  arm : Bool
}

///|
priv struct GasState {
  conf : Conf
  mut in_comment : Bool
}

///|
fn next_until_unescaped(stream : @mode.StringStream, end : String) -> Bool {
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == end && !escaped {
      return false
    }
    escaped = !escaped && next == "\\"
  }
  escaped
}

///|
fn clike_comment(stream : @mode.StringStream, state : GasState) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if ch == "/" && maybe_end {
      state.in_comment = false
      break
    }
    maybe_end = ch == "*"
  }
  Some("comment")
}

///|
impl @mode.ModeState for GasState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for GasState with fn token(self, stream) {
  let state = self
  let conf = self.conf
  if state.in_comment {
    return clike_comment(stream, state)
  }
  if stream.eat_space() {
    return None
  }
  let ch = stream.next().unwrap_or("")
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.in_comment = true
      return clike_comment(stream, state)
    }
  }
  if ch == conf.line_comment {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "\"" {
    ignore(next_until_unescaped(stream, "\""))
    return Some("string")
  }
  if ch == "." {
    ignore(stream.eat_while_re(word_re))
    return conf.directives.get(@js.to_lower(stream.current()))
  }
  if ch == "=" {
    ignore(stream.eat_while_re(word_re))
    return Some("tag")
  }
  if ch == "{" || ch == "}" {
    return Some("bracket")
  }
  if digit_re.matches(ch) {
    if ch == "0" && stream.eat("x") is Some(_) {
      ignore(stream.eat_while_re(hex_re))
      return Some("number")
    }
    ignore(stream.eat_while_re(digit_re))
    return Some("number")
  }
  if word_re.matches(ch) {
    ignore(stream.eat_while_re(word_re))
    if stream.eat(":") is Some(_) {
      return Some("tag")
    }
    return conf.registers.get(@js.to_lower(stream.current()))
  }
  if conf.arm && ch == "#" {
    ignore(stream.eat_while_re(word_re))
    return Some("number")
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gas", (_, spec) => {
    let arch = @js.to_lower(spec.get_string("architecture").unwrap_or("x86"))
    let conf : Conf = if arch == "x86" {
      {
        directives: x86_directives,
        registers: x86_registers,
        line_comment: x86_line_comment,
        arm: false,
      }
    } else if arch == "arm" || arch == "armv6" {
      {
        directives: arm_directives,
        registers: arm_registers,
        line_comment: arm_line_comment,
        arm: true,
      }
    } else {
      {
        directives: x86_directives,
        registers: Map([]),
        line_comment: "",
        arm: false,
      }
    }
    @mode.Mode::new(
      "gas",
      _ => {
        let st : GasState = { conf, in_comment: false, }
        st
      },
      line_comment=conf.line_comment,
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-gas", @mode.ModeSpec::new("gas"))
}

///|
fn init {
  register()
}
