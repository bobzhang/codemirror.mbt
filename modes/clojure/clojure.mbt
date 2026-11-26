// Clojure mode (port of mode/clojure/clojure.js).

///|
using @js {type RegExp}

///|
priv enum IndentTo {
  Null
  Next
  At(Int32)
}

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  prev : Ctx?
  start : Int32
  mut indent_to : IndentTo
}

///|
priv enum Tok {
  Base
  InString
  InComment
}

///|
priv struct ClojureState {
  indent_unit : Int32
  mut ctx : Ctx
  mut last_token : String?
  mut tokenize : Tok
}

///|
let atom_set : Map[String, Unit] = Map::from_array(atoms.map(w => (w, ())))

///|
let special_form_set : Map[String, Unit] = Map::from_array(
  special_forms.map(w => (w, ())),
)

///|
let core_symbol_set : Map[String, Unit] = Map::from_array(
  core_symbols.map(w => (w, ())),
)

///|
let body_parameter_set : Map[String, Unit] = Map::from_array(
  have_body_parameter.map(w => (w, ())),
)

///|
let quote_re : RegExp = RegExp::new("^\"")

///|
let open_re : RegExp = RegExp::new("^[(\\[{]")

///|
let close_re : RegExp = RegExp::new("^[)\\]}]")

///|
let semicolon_re : RegExp = RegExp::new("^;")

///|
let meta_re : RegExp = RegExp::new("^[#'@^`~]")

///|
fn base(
  stream : @mode.StringStream,
  state : ClojureState,
) -> (String?, String?) {
  if stream.eat_space() || stream.eat(",") is Some(_) {
    return (Some("space"), None)
  }
  if stream.matches(number_literal) {
    return (None, Some("number"))
  }
  if stream.matches(character_literal) {
    return (None, Some("string-2"))
  }
  if stream.eat_re(quote_re) is Some(_) {
    state.tokenize = InString
    return in_string(stream, state)
  }
  if stream.eat_re(open_re) is Some(_) {
    return (Some("open"), Some("bracket"))
  }
  if stream.eat_re(close_re) is Some(_) {
    return (Some("close"), Some("bracket"))
  }
  if stream.eat_re(semicolon_re) is Some(_) {
    stream.skip_to_end()
    return (Some("space"), Some("comment"))
  }
  if stream.eat_re(meta_re) is Some(_) {
    return (None, Some("meta"))
  }
  let symbol = match stream.match_re(qualified_symbol) {
    Some(m) => m.text()
    None => ""
  }
  if symbol == "" {
    // advance stream by at least one character so we don't get stuck.
    ignore(stream.next())
    ignore(stream.eat_while_fn(c => !delimiter.matches(c)))
    return (None, Some("error"))
  }
  if symbol == "comment" && state.last_token == Some("(") {
    state.tokenize = InComment
    return in_comment(stream, state)
  }
  if atom_set.contains(symbol) || @js.str_char_at(symbol, 0) == ":" {
    return (Some("symbol"), Some("atom"))
  }
  if special_form_set.contains(symbol) || core_symbol_set.contains(symbol) {
    return (Some("symbol"), Some("keyword"))
  }
  if state.last_token == Some("(") {
    return (Some("symbol"), Some("builtin")) // other operator
  }
  (Some("symbol"), Some("variable"))
}

///|
fn in_string(
  stream : @mode.StringStream,
  state : ClojureState,
) -> (String?, String?) {
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == "\"" && !escaped {
      state.tokenize = Base
      break
    }
    escaped = !escaped && next == "\\"
  }
  (None, Some("string"))
}

///|
fn in_comment(
  stream : @mode.StringStream,
  state : ClojureState,
) -> (String?, String?) {
  let mut parenthesis_count = 1
  while stream.next() is Some(next) {
    if next == ")" {
      parenthesis_count -= 1
    }
    if next == "(" {
      parenthesis_count += 1
    }
    if parenthesis_count == 0 {
      stream.back_up(1)
      state.tokenize = Base
      break
    }
  }
  (Some("space"), Some("comment"))
}

///|
impl @mode.ModeState for ClojureState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for ClojureState with fn token(self, stream) {
  let state = self
  if stream.sol() && !(state.ctx.indent_to is At(_)) {
    state.ctx.indent_to = At(state.ctx.start + 1)
  }
  let (type_, style) = match state.tokenize {
    Base => base(stream, state)
    InString => in_string(stream, state)
    InComment => in_comment(stream, state)
  }
  let current = stream.current()
  if type_ != Some("space") {
    if state.last_token == Some("(") && state.ctx.indent_to is Null {
      if type_ == Some("symbol") && body_parameter_set.contains(current) {
        state.ctx.indent_to = At(state.ctx.start + state.indent_unit)
      } else {
        state.ctx.indent_to = Next
      }
    } else if state.ctx.indent_to is Next {
      state.ctx.indent_to = At(stream.column())
    }
    state.last_token = Some(current)
  }
  if type_ == Some("open") {
    state.ctx = {
      prev: Some(state.ctx),
      start: stream.column(),
      indent_to: Null,
    }
  } else if type_ == Some("close") {
    state.ctx = state.ctx.prev.unwrap_or(state.ctx)
  }
  style
}

///|
impl @mode.ModeState for ClojureState with fn indent(self, _text_after, _line) {
  match self.ctx.indent_to {
    At(i) => Some(i)
    _ => Some(self.ctx.start + 1)
  }
}

///|
impl @mode.ModeState for ClojureState with fn get(self, key) {
  match key {
    "lastToken" =>
      match self.last_token {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn clojure_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "clojure",
    _ => {
      let st : ClojureState = {
        indent_unit: config.indent_unit,
        ctx: { prev: None, start: 0, indent_to: At(0), },
        last_token: None,
        tokenize: Base,
      }
      st
    },
    has_indent=true,
    line_comment=";;",
    props={
      "closeBrackets": { "pairs": "()[]{}\"\"" },
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [atoms, special_forms, core_symbols] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "clojure", hint)
  @mode.define_mode("clojure", clojure_mode)
  for mime in ["text/x-clojure", "text/x-clojurescript", "application/edn"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("clojure"))
  }
}

///|
fn init {
  register()
}
