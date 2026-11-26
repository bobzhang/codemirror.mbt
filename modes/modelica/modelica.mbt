// Modelica mode (port of mode/modelica/modelica.js).

///|
using @js {type RegExp}

///|
let single_op_re : RegExp = RegExp::new("[;=\\(:\\),{}.*<>+\\-\\/^\\[\\]]")

///|
let double_op_re : RegExp = RegExp::new(
  "(:=|<=|>=|==|<>|\\.\\+|\\.\\-|\\.\\*|\\.\\/|\\.\\^)",
)

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let non_digit_re : RegExp = RegExp::new("[_a-zA-Z]")

///|
let not_quote_re : RegExp = RegExp::new("[^']")

///|
let indent_res : Array[RegExp] = [
  RegExp::new("(algorithm)"),
  RegExp::new("(equation)"),
  RegExp::new("(initial algorithm)"),
  RegExp::new("(initial equation)"),
  RegExp::new("(end)"),
]

///|
priv enum Tok {
  LineComment
  BlockComment
  Str
  Ident
  QIdent
  UnsignedNumber
}

///|
priv struct Conf {
  indent_unit : Int32
  keywords : Map[String, Unit]
  builtin : Map[String, Unit]
  atoms : Map[String, Unit]
}

///|
priv struct ModelicaState {
  conf : Conf
  mut tokenize : Tok?
  mut level : Int32
  mut sol : Bool
}

///|
fn run(
  tok : Tok,
  stream : @mode.StringStream,
  state : ModelicaState,
) -> String? {
  match tok {
    LineComment => {
      stream.skip_to_end()
      state.tokenize = None
      Some("comment")
    }
    BlockComment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if maybe_end && ch == "/" {
          state.tokenize = None
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
    Str => {
      let mut escaped = false
      while stream.next() is Some(ch) {
        if ch == "\"" && !escaped {
          state.tokenize = None
          state.sol = false
          break
        }
        escaped = !escaped && ch == "\\"
      }
      Some("string")
    }
    Ident => {
      ignore(stream.eat_while_re(digit_re))
      while stream.eat_re(digit_re) is Some(_) ||
            stream.eat_re(non_digit_re) is Some(_) {

      }
      let cur = stream.current()
      if state.sol &&
        (
          cur == "package" ||
          cur == "model" ||
          cur == "when" ||
          cur == "connector"
        ) {
        state.level += 1
      } else if state.sol && cur == "end" && state.level > 0 {
        state.level -= 1
      }
      state.tokenize = None
      state.sol = false
      let conf = state.conf
      if conf.keywords.contains(cur) {
        Some("keyword")
      } else if conf.builtin.contains(cur) {
        Some("builtin")
      } else if conf.atoms.contains(cur) {
        Some("atom")
      } else {
        Some("variable")
      }
    }
    QIdent => {
      while stream.eat_re(not_quote_re) is Some(_) {

      }
      state.tokenize = None
      state.sol = false
      if stream.eat("'") is Some(_) {
        Some("variable")
      } else {
        Some("error")
      }
    }
    UnsignedNumber => {
      ignore(stream.eat_while_re(digit_re))
      if stream.eat(".") is Some(_) {
        ignore(stream.eat_while_re(digit_re))
      }
      if stream.eat("e") is Some(_) || stream.eat("E") is Some(_) {
        if stream.eat("-") is None {
          ignore(stream.eat("+"))
        }
        ignore(stream.eat_while_re(digit_re))
      }
      state.tokenize = None
      state.sol = false
      Some("number")
    }
  }
}

///|
impl @mode.ModeState for ModelicaState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for ModelicaState with fn token(self, stream) {
  let state = self
  match state.tokenize {
    Some(t) => return run(t, stream, state)
    None => ()
  }
  if stream.sol() {
    state.sol = true
  }
  // WHITESPACE
  if stream.eat_space() {
    state.tokenize = None
    return None
  }
  let ch = stream.next().unwrap_or("")
  let tok = if ch == "/" && stream.eat("/") is Some(_) {
    LineComment
  } else if ch == "/" && stream.eat("*") is Some(_) {
    BlockComment
  } else if double_op_re.matches(ch + stream.peek().unwrap_or("undefined")) {
    ignore(stream.next())
    state.tokenize = None
    return Some("operator")
  } else if single_op_re.matches(ch) {
    state.tokenize = None
    return Some("operator")
  } else if non_digit_re.matches(ch) {
    Ident
  } else if ch == "'" && stream.peek() is Some(p) && p != "'" {
    QIdent
  } else if ch == "\"" {
    Str
  } else if digit_re.matches(ch) {
    UnsignedNumber
  } else {
    state.tokenize = None
    return Some("error")
  }
  state.tokenize = Some(tok)
  run(tok, stream, state)
}

///|
impl @mode.ModeState for ModelicaState with fn indent(self, text_after, _line) {
  if self.tokenize is Some(_) {
    return None
  }
  let mut level = self.level
  for r in indent_res {
    if r.matches(text_after) {
      level -= 1
    }
  }
  Some(if level > 0 { self.conf.indent_unit * level } else { 0 })
}

///|
fn spec_set(spec : @mode.ModeSpec, key : String) -> Map[String, Unit] {
  let m = Map([])
  match spec.get(key) {
    Some(Object(o)) =>
      for k, _ in o {
        m[k] = ()
      }
    _ => ()
  }
  m
}

///|
fn word_object(s : String) -> Json {
  let o : Map[String, Json] = Map([])
  for w in @js.str_split(s, " ") {
    o[w] = Json::boolean(true)
  }
  Json::object(o)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("modelica", (config, spec) => {
    let conf : Conf = {
      indent_unit: config.indent_unit,
      keywords: spec_set(spec, "keywords"),
      builtin: spec_set(spec, "builtin"),
      atoms: spec_set(spec, "atoms"),
    }
    @mode.Mode::new(
      "modelica",
      _ => {
        let st : ModelicaState = { conf, tokenize: None, level: 0, sol: true, }
        st
      },
      has_indent=true,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  let hint = @js.JsVal::array()
  for list in [keywords_str, builtin_str, atoms_str] {
    for w in @js.str_split(list, " ") {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "text/x-modelica", hint)
  @mode.define_mime("text/x-modelica", {
    name: "modelica",
    options: {
      "keywords": word_object(keywords_str),
      "builtin": word_object(builtin_str),
      "atoms": word_object(atoms_str),
      "helperType": Json::string("text/x-modelica"),
    },
  })
}

///|
fn init {
  register()
}
