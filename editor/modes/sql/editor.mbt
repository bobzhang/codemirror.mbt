///|
priv struct Editor {
  state : @shared.EditorState
  hooks : JsHooks
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (start, end, style) = self.state.read_raw(
    stream.string,
    stream.start,
    stream.pos,
    line_start=stream.line_start,
    column=() => stream.column(),
    indentation=() => stream.indentation(),
    lowercase=(line, a, b) => @mode.to_lower(@mode.str_slice(line, a, b)),
    hook?=if self.hooks.is_empty() {
      None
    } else {
      Some((key, start, pos) => self.hooks.call(key, start, pos, stream, self))
    },
  )
  stream.pos = end
  stream.start = start
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  self.state.indent(after)
}

///|
pub fn sql_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let template = @shared.EditorState::new(
    spec.options,
    indent_unit=config.indent_unit,
    foreign_words~,
    foreign_rule~,
  )
  let hooks = JsHooks::from_spec(spec)
  @mode.Mode::new(
    "sql",
    _ => {
      let editor : Editor = { state: template.copy_for_editor(), hooks, }
      editor
    },
    has_indent=true,
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment=template.line_comment(),
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "config": Json::object(spec.options),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sql", sql_mode)
  for entry in @shared.dialect_specs() {
    let (mime, text) = entry
    let spec = @json.parse(text) catch { _ => Json::null() }
    @mode.define_mime(mime, @mode.ModeSpec::from_json(spec))
  }
}

///|
fn init {
  register()
}
