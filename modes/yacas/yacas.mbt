// Yacas mode (port of mode/yacas/yacas.js).

///|
using @js {type RegExp}

///|
let bodied_ops : Array[String] = [
  "Assert", "BackQuote", "D", "Defun", "Deriv", "For", "ForEach", "FromFile", "FromString",
  "Function", "Integrate", "InverseTaylor", "Limit", "LocalSymbols", "Macro", "MacroRule",
  "MacroRulePattern", "NIntegrate", "Rule", "RulePattern", "Subst", "TD", "TExplicitSum",
  "TSum", "Taylor", "Taylor1", "Taylor2", "Taylor3", "ToFile", "ToStdout", "ToString",
  "TraceRule", "Until", "While",
]

///|
let p_float_form : String = "(?:(?:\\.\\d+|\\d+\\.\\d*|\\d+)(?:[eE][+-]?\\d+)?)"

///|
let p_identifier : String = "(?:[a-zA-Z\\$'][a-zA-Z0-9\\$']*)"

///|
let re_float_form : RegExp = RegExp::new(p_float_form)

///|
let re_identifier : RegExp = RegExp::new(p_identifier)

///|
let re_pattern : RegExp = RegExp::new(p_identifier + "?_" + p_identifier)

///|
let re_function_like : RegExp = RegExp::new(p_identifier + "\\s*\\(")

///|
let call_re : RegExp = RegExp::new("^(\\w+)\\s*\\(")

///|
let rule_re : RegExp = RegExp::new("\\d+ *#")

///|
let bracket_re : RegExp = RegExp::new("(?:\\[|\\]|{|}|\\(|\\))")

///|
let operator_re : RegExp = RegExp::new(
  "(?:\\\\|\\+|\\-|\\*|\\/|,|;|\\.|:|@|~|=|>|<|&|\\||_|`|'|\\^|\\?|!|%|#)",
)

///|
priv enum Tok {
  Base
  Str
  Comment
}

///|
priv struct YacasState {
  indent_unit : Int32
  mut tokenize : Tok
  scopes : Array[String]
}

///|
fn token_base(stream : @mode.StringStream, state : YacasState) -> String? {
  let ch = stream.next().unwrap_or("")
  // string
  if ch == "\"" {
    state.tokenize = Str
    return token_string(stream, state)
  }
  // comment
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize = Comment
      return token_comment(stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  // go back one character
  stream.back_up(1)
  // update scope info
  match stream.match_re(call_re, consume=false) {
    Some(m) if bodied_ops.contains(m.group(1).unwrap_or("")) =>
      state.scopes.push("bodied")
    _ => ()
  }
  let mut scope = state.scopes.last()
  if scope == Some("bodied") && ch == "[" {
    ignore(state.scopes.pop())
  }
  if ch == "[" || ch == "{" || ch == "(" {
    state.scopes.push(ch)
  }
  scope = state.scopes.last()
  if (scope == Some("[") && ch == "]") ||
    (scope == Some("{") && ch == "}") ||
    (scope == Some("(") && ch == ")") {
    ignore(state.scopes.pop())
  }
  if ch == ";" {
    while scope == Some("bodied") {
      ignore(state.scopes.pop())
      scope = state.scopes.last()
    }
  }
  // look for ordered rules
  if stream.matches(rule_re) {
    return Some("qualifier")
  }
  // look for numbers
  if stream.matches(re_float_form) {
    return Some("number")
  }
  // look for placeholders
  if stream.matches(re_pattern) {
    return Some("variable-3")
  }
  // match all braces separately
  if stream.matches(bracket_re) {
    return Some("bracket")
  }
  // literals looking like function calls
  if stream.matches(re_function_like) {
    stream.back_up(1)
    return Some("variable")
  }
  // all other identifiers
  if stream.matches(re_identifier) {
    return Some("variable-2")
  }
  // operators
  if stream.matches(operator_re) {
    return Some("operator")
  }
  // everything else is an error
  Some("error")
}

///|
fn token_string(stream : @mode.StringStream, state : YacasState) -> String? {
  let mut end = false
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == "\"" && !escaped {
      end = true
      break
    }
    escaped = !escaped && next == "\\"
  }
  if end && !escaped {
    state.tokenize = Base
  }
  Some("string")
}

///|
fn token_comment(stream : @mode.StringStream, state : YacasState) -> String? {
  let mut prev = None
  while stream.next() is Some(next) {
    if prev == Some("*") && next == "/" {
      state.tokenize = Base
      break
    }
    prev = Some(next)
  }
  Some("comment")
}

///|
impl @mode.ModeState for YacasState with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for YacasState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  match self.tokenize {
    Base => token_base(stream, self)
    Str => token_string(stream, self)
    Comment => token_comment(stream, self)
  }
}

///|
impl @mode.ModeState for YacasState with fn indent(self, text_after, _line) {
  if !(self.tokenize is Base) {
    return None
  }
  let delta = if text_after == "]" ||
    text_after == "];" ||
    text_after == "}" ||
    text_after == "};" ||
    text_after == ");" {
    -1
  } else {
    0
  }
  Some((self.scopes.length() + delta) * self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yacas", (config, _) => {
    @mode.Mode::new(
      "yacas",
      _ => {
        let st : YacasState = {
          indent_unit: config.indent_unit,
          tokenize: Base,
          scopes: [],
        }
        st
      },
      has_indent=true,
      electric_chars="{}[]();",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  @mode.define_mime("text/x-yacas", @mode.ModeSpec::new("yacas"))
}

///|
fn init {
  register()
}
