// TTCN configuration file mode (port of mode/ttcn-cfg/ttcn-cfg.js).

///|
using @js {type RegExp}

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
let operator_re : RegExp = RegExp::new("[\\|]")

///|
let punc_re : RegExp = RegExp::new("[:=]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let section_re : RegExp = RegExp::new("[\\w_\\]]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct Conf {
  keywords : Map[String, Unit]
  file_n_ctrl_mask_options : Map[String, Unit]
  external_commands : Map[String, Unit]
  multi_line_strings : Bool
  indent_statements : Bool
  cur_punc : Ref[String?]
}

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct CfgState {
  conf : Conf
  /// The open string's quote, if inside a string.
  mut string_quote : String?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : CfgState) -> String? {
  let conf = state.conf
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    state.string_quote = Some(ch)
    return token_string(ch, stream, state)
  }
  if punc_re.matches(ch) {
    conf.cur_punc.val = Some(ch)
    return Some("punctuation")
  }
  if ch == "#" {
    stream.skip_to_end()
    return Some("comment")
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  if ch == "[" {
    ignore(stream.eat_while_re(section_re))
    return Some("number sectionTitle")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  if conf.keywords.contains(cur) {
    return Some("keyword")
  }
  if conf.file_n_ctrl_mask_options.contains(cur) {
    return Some("negative fileNCtrlMaskOptions")
  }
  if conf.external_commands.contains(cur) {
    return Some("negative externalCommands")
  }
  Some("variable")
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  state : CfgState,
) -> String? {
  let mut escaped = false
  let mut end = false
  while stream.next() is Some(next) {
    if next == quote && !escaped {
      // look if the character if the quote is like the B in '10100010'B
      match stream.peek() {
        Some(a) => {
          let a = @js.to_lower(a)
          if a == "b" || a == "h" || a == "o" {
            ignore(stream.next())
          }
        }
        None => ()
      }
      end = true
      break
    }
    escaped = !escaped && next == "\\"
  }
  if end || !(escaped || state.conf.multi_line_strings) {
    state.string_quote = None
  }
  Some("string")
}

///|
fn push_context(state : CfgState, col : Int32, type_ : String) -> Ctx {
  let mut indent = state.indented
  if state.context.type_ == "statement" {
    indent = state.context.indented
  }
  state.context = {
    indented: indent,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : CfgState) -> Ctx {
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  state.context
}

///|
impl @mode.ModeState for CfgState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CfgState with fn token(self, stream) {
  let state = self
  let conf = self.conf
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
  }
  if stream.eat_space() {
    return None
  }
  conf.cur_punc.val = None
  let style = match state.string_quote {
    Some(q) => token_string(q, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = conf.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some(":") || cur_punc == Some(",")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(state))
  } else if cur_punc == Some("{") {
    ignore(push_context(state, stream.column(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, stream.column(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, stream.column(), ")"))
  } else if cur_punc == Some("}") {
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
    if ctx.type_ == "}" {
      ctx = pop_context(state)
    }
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
  } else if cur_punc == Some(ctx.type_) {
    ignore(pop_context(state))
  } else if conf.indent_statements &&
    (
      ((ctx.type_ == "}" || ctx.type_ == "top") && cur_punc != Some(";")) ||
      (ctx.type_ == "statement" && cur_punc == Some("newstatement"))
    ) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ttcn-cfg", (config, spec) => {
    let conf : Conf = {
      keywords: spec_set(spec, "keywords"),
      file_n_ctrl_mask_options: spec_set(spec, "fileNCtrlMaskOptions"),
      external_commands: spec_set(spec, "externalCommands"),
      multi_line_strings: spec.get_bool("multiLineStrings"),
      indent_statements: !(spec.get("indentStatements") is Some(False)),
      cur_punc: { val: None, },
    }
    @mode.Mode::new(
      "ttcn-cfg",
      basecolumn => {
        let st : CfgState = {
          conf,
          string_quote: None,
          context: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            type_: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
          start_of_line: true,
        }
        st
      },
      electric_chars="{}",
      line_comment="#",
      props={ "fold": Json::string("brace") },
    )
  })
  for entry in mime_specs {
    let (mime, text) = entry
    @mode.define_mime(
      mime,
      @mode.ModeSpec::from_json(@json.parse(text) catch { _ => Json::null() }),
    )
  }
}

///|
fn init {
  register()
}
