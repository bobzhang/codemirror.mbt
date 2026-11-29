///|
priv struct Editor {
  state : State
  indent_unit : Int32
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: { ..self.state, }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    Some((() => stream.indentation(), () => stream.column())),
    None,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _line) {
  if self.state.string_quote is Some(_) {
    return Some(0)
  }
  let first_char = text_after.get(0)
  let mut ctx = self.state.ctx
  let closing = ctx.type_.length() == 1 && first_char == Some(ctx.type_[0])
  if (ctx.flags & braceless) != 0 {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  if ctx.type_ == "block" {
    Some(
      ctx.pos.0 + (if first_char == Some('{') { 0 } else { self.indent_unit }),
    )
  } else if (ctx.flags & align_yes) != 0 {
    Some(ctx.pos.1 + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.pos.0 + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.register_helper("wordChars", "r", @js.RegExp::new("[\\w.]").to_jsval())
  let hint = @js.JsVal::array()
  for list in [common_atoms, common_builtins, common_keywords] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "r", hint)
  @mode.define_mode("r", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "r",
      _ => Editor::{
        state: State::start(cur_punc, -config.indent_unit),
        indent_unit: config.indent_unit,
      },
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-rsrc", @mode.ModeSpec::new("r"))
}

///|
fn init {
  register()
}
