// sTeX / LaTeX mode (port of mode/stex/stex.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
/// A command "plugin". Plugins are shared between copies of the state, as
/// in the original.
priv struct Plug {
  name : String
  style : String
  styles : Array[String]
  mut bracket_no : Int32
  mut argument : String?
}

///|
fn Plug::style_identifier(self : Plug) -> String? {
  if self.name == "DEFAULT" {
    return None
  }
  match self.styles.get(self.bracket_no - 1) {
    Some(s) if s != "" => Some(s)
    _ => None
  }
}

///|
fn Plug::open_bracket(self : Plug) -> Unit {
  if self.name != "DEFAULT" {
    self.bracket_no += 1
  }
}

///|
let plugin_styles : Map[String, Array[String]] = {
  "importmodule": ["string", "builtin"],
  "documentclass": ["", "atom"],
  "usepackage": ["atom"],
  "begin": ["atom"],
  "end": ["atom"],
  "label": ["atom"],
  "ref": ["atom"],
  "eqref": ["atom"],
  "cite": ["atom"],
  "bibitem": ["atom"],
  "Bibitem": ["atom"],
  "RBibitem": ["atom"],
}

///|
fn new_plug(name : String) -> Plug {
  match plugin_styles.get(name) {
    Some(styles) =>
      { name, style: "tag", styles, bracket_no: 0, argument: None, }
    None =>
      {
        name: "DEFAULT",
        style: "tag",
        styles: [],
        bracket_no: 0,
        argument: None,
      }
  }
}

///|
priv enum F {
  Normal
  Math(String?)
  BeginParams
}

///|
priv struct StexState {
  cmd_state : Array[Plug]
  mut f : F
}

///|
let command_re : RegExp = re("^\\\\[a-zA-Z@]+")

///|
let escape_re : RegExp = re("^\\\\[$&%#{}_]")

///|
let space_ctl_re : RegExp = re("^\\\\[,;!\\/\\\\]")

///|
let digit_re : RegExp = re("\\d")

///|
let atom_re : RegExp = re("[\\w.%]")

///|
let word_re : RegExp = re("[\\w\\-_]")

///|
fn normal(source : @mode.StringStream, state : StexState) -> String? {
  // Do we look like '\command' ?  If so, attempt to apply the plugin 'command'
  if source.matches(command_re) {
    let cmd_name = @js.str_slice(source.current(), 1, source.current().length())
    let plug = new_plug(cmd_name)
    state.cmd_state.push(plug)
    state.f = BeginParams
    return Some(plug.style)
  }
  // escape characters
  if source.matches(escape_re) {
    return Some("tag")
  }
  // white space control characters
  if source.matches(space_ctl_re) {
    return Some("tag")
  }
  // find if we're starting various math modes
  for pair in [("\\[", "\\]"), ("\\(", "\\)"), ("$$", "$$"), ("$", "$")] {
    let (open, close) = pair
    if source.match_str(open) {
      state.f = Math(Some(close))
      return Some("keyword")
    }
  }
  let ch = source.next().unwrap_or("")
  if ch == "%" {
    source.skip_to_end()
    Some("comment")
  } else if ch == "}" || ch == "]" {
    if state.cmd_state.length() > 0 {
      state.f = BeginParams
    } else {
      return Some("error")
    }
    Some("bracket")
  } else if ch == "{" || ch == "[" {
    state.cmd_state.push(new_plug("DEFAULT"))
    Some("bracket")
  } else if digit_re.matches(ch) {
    ignore(source.eat_while_re(atom_re))
    Some("atom")
  } else {
    ignore(source.eat_while_re(word_re))
    // the non-default plugin closest to the end of the list
    let mut plug = None
    for i = state.cmd_state.length() - 1; i >= 0; i = i - 1 {
      if state.cmd_state[i].name != "DEFAULT" {
        plug = Some(state.cmd_state[i])
        break
      }
    }
    match plug {
      Some(p) => {
        if p.name == "begin" {
          p.argument = Some(source.current())
        }
        p.style_identifier()
      }
      None => None
    }
  }
}

///|
let math_command_re : RegExp = re("^\\\\[a-zA-Z@]+")

///|
let math_var_re : RegExp = re("^[a-zA-Z]+")

///|
let math_space_ctl_re : RegExp = re("^\\\\[,;!\\/]")

///|
let math_special_re : RegExp = re("^[\\^_&]")

///|
let math_plain_re : RegExp = re("^[+\\-<>|=,\\/@!*:;'\"`~#?]")

///|
let math_number_re : RegExp = re("^(\\d+\\.\\d*|\\d*\\.\\d+|\\d+)")

///|
fn in_math_mode(
  source : @mode.StringStream,
  state : StexState,
  end_mode_seq : String?,
) -> String? {
  if source.eat_space() {
    return None
  }
  if end_mode_seq is Some(end) && end != "" && source.match_str(end) {
    state.f = Normal
    return Some("keyword")
  }
  if source.matches(math_command_re) {
    return Some("tag")
  }
  if source.matches(math_var_re) {
    return Some("variable-2")
  }
  // escape characters
  if source.matches(escape_re) {
    return Some("tag")
  }
  // white space control characters
  if source.matches(math_space_ctl_re) {
    return Some("tag")
  }
  // special math-mode characters
  if source.matches(math_special_re) {
    return Some("tag")
  }
  // non-special characters
  if source.matches(math_plain_re) {
    return None
  }
  if source.matches(math_number_re) {
    return Some("number")
  }
  let ch = source.next().unwrap_or("")
  if ch == "{" || ch == "}" || ch == "[" || ch == "]" || ch == "(" || ch == ")" {
    return Some("bracket")
  }
  if ch == "%" {
    source.skip_to_end()
    return Some("comment")
  }
  Some("error")
}

///|
let blank_re : RegExp = re("[ \\t\\r]")

///|
fn begin_params(source : @mode.StringStream, state : StexState) -> String? {
  let ch = source.peek().unwrap_or("")
  if ch == "{" || ch == "[" {
    match state.cmd_state.last() {
      Some(p) => p.open_bracket()
      None => ()
    }
    ignore(source.eat(ch))
    state.f = Normal
    return Some("bracket")
  }
  if ch != "" && blank_re.matches(ch) {
    ignore(source.eat(ch))
    return None
  }
  state.f = Normal
  ignore(state.cmd_state.pop())
  normal(source, state)
}

///|
impl @mode.ModeState for StexState with fn copy(self) {
  { cmd_state: self.cmd_state.copy(), f: self.f, }
}

///|
impl @mode.ModeState for StexState with fn token(self, stream) {
  match self.f {
    Normal => normal(stream, self)
    Math(end) => in_math_mode(stream, self, end)
    BeginParams => begin_params(stream, self)
  }
}

///|
impl @mode.ModeState for StexState with fn blank_line(self) {
  self.f = Normal
  self.cmd_state.clear()
  None
}

///|
pub fn stex_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let in_math = spec.get_bool("inMathMode")
  @mode.Mode::new(
    "stex",
    _ => {
      let st : StexState = {
        cmd_state: [],
        f: if in_math {
          Math(None)
        } else {
          Normal
        },
      }
      st
    },
    line_comment="%",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("stex", stex_mode)
  @mode.define_mime("text/x-stex", @mode.ModeSpec::new("stex"))
  @mode.define_mime("text/x-latex", @mode.ModeSpec::new("stex"))
}

///|
fn init {
  register()
}
