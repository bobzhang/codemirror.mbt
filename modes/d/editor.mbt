///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent_unit : Int32
  hooks : Map[String, (@mode.StringStream, Editor) -> String??]
  mut cur_punc : String?
}

///|
priv struct Editor {
  conf : Conf
  lex : State
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn push_context(state : Editor, col : Int32, type_ : String) -> Ctx {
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
  { ..self, lex: { ..self.lex, }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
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
  conf.cur_punc = None
  let style = self.read(stream)
  if style == Some("comment") || style == Some("meta") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = conf.cur_punc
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
  } else if ((ctx.type_ == "}" || ctx.type_ == "top") && cur_punc != Some(";")) ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _line) {
  if self.lex.phase is Some(_) {
    return None
  }
  let conf = self.conf
  let mut ctx = self.context
  let first_char = text_after.get(0)
  if ctx.type_ == "statement" && first_char == Some('}') {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = ctx.type_.length() == 1 && first_char == ctx.type_.get(0)
  if ctx.type_ == "statement" {
    Some(
      ctx.indented +
      (if first_char == Some('{') { 0 } else { conf.statement_indent_unit }),
    )
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { conf.indent_unit }))
  }
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "indented" => Json::number(self.indented.to_double())
    "startOfLine" => Json::boolean(self.start_of_line)
    "tokenize" =>
      if self.lex.phase is None {
        Json::null()
      } else {
        Json::string("tokenize")
      }
    _ => Json::null()
  }
}

///|
fn Editor::read(self : Editor, stream : @mode.StringStream) -> String? {
  let (end, style, punctuation) = if self.lex.phase is None &&
    !self.conf.hooks.is_empty() &&
    self.conf.hooks.get(@js.str_char_at(stream.string, stream.pos))
    is Some(hook) {
    let first = stream.next().unwrap_or("").get(0)
    match hook(stream, self) {
      Some(style) => return style
      None =>
        self.lex.base(
          stream.string,
          first,
          stream.pos,
          stream.start,
          @js.str_slice,
        )
    }
  } else {
    self.lex.read(stream.string, stream.pos, stream.start, @js.str_slice)
  }
  if punctuation is Some(_) {
    self.conf.cur_punc = punctuation
  }
  stream.pos = end
  style
}

///|
extern "js" fn prop_is_enumerable(o : @js.JsVal, k : String) -> Bool = "(o, k) => Object.prototype.propertyIsEnumerable.call(o, k)"

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> ((String) -> Bool)? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) => Some(word => prop_is_enumerable(v, word))
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(word => m.contains(word))
        }
      }
    _ => None
  }
}

///|
fn foreign_hooks(
  spec : @mode.ModeSpec,
) -> Map[String, (@mode.StringStream, Editor) -> String??]? {
  guard spec.get("hooks") is Some(j) else { return None }
  guard @mode.foreign_value(j) is Some(obj) else { return None }
  let hooks : Map[String, (@mode.StringStream, Editor) -> String??] = Map([])
  for k in obj.keys() {
    let f = obj.get(k)
    if f.is_function() {
      hooks[k] = (stream, state) => {
        let r = @mode.call_foreign(f, stream, state, [])
        if r.is_bool() && !r.as_bool() {
          None
        } else if r.is_nullish() {
          Some(None)
        } else {
          Some(Some(r.as_string()))
        }
      }
    }
  }
  Some(hooks)
}

///|
pub fn d_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let is_d = spec.get_string("dialect") == Some("d")
  let never = (_ : String) => false
  let defaults = if is_d {
    d_rules
  } else {
    {
      ..d_rules,
      keywords: never,
      builtin: never,
      block_keywords: never,
      atoms: never,
    }
  }
  let hooks = foreign_hooks(spec)
  let rules : Rules = {
    keywords: spec_words(spec, "keywords").unwrap_or(defaults.keywords),
    builtin: spec_words(spec, "builtin").unwrap_or(defaults.builtin),
    block_keywords: spec_words(spec, "blockKeywords").unwrap_or(
      defaults.block_keywords,
    ),
    atoms: spec_words(spec, "atoms").unwrap_or(defaults.atoms),
    multi_line_strings: spec.get_bool("multiLineStrings"),
    metadata: is_d && hooks is None,
  }
  let indent_unit = config.indent_unit
  let conf : Conf = {
    indent_unit,
    statement_indent_unit: match spec.get_int("statementIndentUnit") {
      Some(n) if n != 0 => n
      _ => indent_unit
    },
    hooks: hooks.unwrap_or({}),
    cur_punc: None,
  }
  @mode.Mode::new(
    "d",
    basecolumn => {
      let st : Editor = {
        conf,
        lex: { rules, phase: None, },
        context: {
          indented: basecolumn - indent_unit,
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
    has_indent=true,
    electric_chars="{}",
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment="//",
    props={ "fold": Json::string("brace") },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("d", d_mode)
  @mode.define_mime("text/x-d", {
    name: "d",
    options: { "dialect": Json::string("d") },
  })
}

///|
fn init {
  register()
}
