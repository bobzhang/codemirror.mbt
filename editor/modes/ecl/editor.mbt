///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct EclState {
  indent_unit : Int32
  lex : @shared.State
  mut context : Ctx
  mut indented : Int32
}

///|
fn push_context(state : EclState, col : Int32, type_ : String) -> Ctx {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : EclState) -> Ctx {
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
impl @mode.ModeState for EclState with fn copy(self) {
  { ..self, lex: self.lex.copy(), }
}

///|
impl @mode.ModeState for EclState with fn token(self, stream) {
  let state = self
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.lex.start_line()
  }
  if stream.eat_space() {
    return None
  }
  let mut cur_punc : String? = None
  let style = @lexer.editor_token(stream, (input, pos) => {
    state.lex.read_nonspace(input, pos, p => cur_punc = Some(p))
  })
  if style == Some("comment") || style == Some("meta") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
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
  } else if ctx.type_ == "}" ||
    ctx.type_ == "top" ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  style
}

///|
impl @mode.ModeState for EclState with fn indent(self, text_after, _line) {
  if !self.lex.in_code() {
    return Some(0)
  }
  let mut ctx = self.context
  let first_char = text_after.get(0)
  if ctx.type_ == "statement" && first_char == Some('}') {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = ctx.type_.length() == 1 && first_char == ctx.type_.get(0)
  if ctx.type_ == "statement" {
    Some(
      ctx.indented +
      (if first_char == Some('{') { 0 } else { self.indent_unit }),
    )
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ecl", (config, _) => {
    @mode.Mode::new(
      "ecl",
      basecolumn => {
        let st : EclState = {
          indent_unit: config.indent_unit,
          lex: @shared.State::new(),
          context: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            type_: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
        }
        st
      },
      has_indent=true,
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-ecl", @mode.ModeSpec::new("ecl"))
}

///|
fn init {
  register()
}
