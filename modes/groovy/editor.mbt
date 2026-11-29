///|
fn Tok::is_base(self : Tok) -> Bool {
  self is (Base | BaseUntilBrace(_))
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
priv struct Editor {
  lex : State
  indent_unit : Int32
  mut context : Ctx
  mut indented : Int32
}

///|
fn push_context(state : Editor, col : Int32, type_ : String) -> Ctx {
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
fn pop_context(state : Editor) -> Ctx {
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
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, lex: { ..self.lex, stack: self.lex.stack.copy(), }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let state = self
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    // Automatic semicolon insertion
    if ctx.type_ == "statement" &&
      !expect_expression(state.lex.last_token, true) {
      ignore(pop_context(state))
      ctx = state.context
    }
  }
  if stream.eat_space() {
    return None
  }
  let cursor : Cursor = {
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
  }
  let style = state.lex.read(cursor)
  stream.pos = cursor.pos
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.lex.punctuation
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(state))
  } else if cur_punc == Some("->") &&
    ctx.type_ == "statement" &&
    (match ctx.prev {
      Some(p) => p.type_ == "}"
      None => false
    }) {
    // Handle indentation for {x -> \n ... }
    ignore(pop_context(state))
    state.context.align = Some(false)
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
impl @mode.ModeState for Editor with fn indent(self, text_after, _line) {
  if !self.lex.top().is_base() {
    return None
  }
  let first_char = text_after.get(0)
  let mut ctx = self.context
  if ctx.type_ == "statement" && !expect_expression(self.lex.last_token, true) {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = ctx.type_.length() == 1 && first_char == Some(ctx.type_[0])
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
  @mode.define_mode("groovy", (config, _) => {
    @mode.Mode::new(
      "groovy",
      basecolumn => {
        let st : Editor = {
          indent_unit: config.indent_unit,
          lex: State::new(),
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
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={
        "closeBrackets": { "triples": "'\"" },
        "fold": Json::string("brace"),
      },
    )
  })
  @mode.define_mime("text/x-groovy", @mode.ModeSpec::new("groovy"))
}

///|
fn init {
  register()
}
