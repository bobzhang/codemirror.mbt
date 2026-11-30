///|
/// Converts a `{name, next}` linked list given in the mode options.
fn vars_of_json(j : Json?) -> Array[String] {
  let names = []
  let mut node = j
  while node is Some(Object(o)) {
    names.push(
      match o.get("name") {
        Some(String(name)) => name
        _ => "undefined"
      },
    )
    node = o.get("next")
  }
  names
}

///|
pub fn register_modes() -> Unit {
  @mode.define_mode("haxe", (config, spec) => {
    let start = @shared.state_factory(
      indent_unit=config.indent_unit,
      local_vars=vars_of_json(spec.get("localVars")),
      global_vars=vars_of_json(spec.get("globalVars")),
    )
    @mode.Mode::new(
      "haxe",
      basecolumn => EditorState(start(basecolumn)),
      has_indent=true,
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  @mode.define_mime("text/x-haxe", @mode.ModeSpec::new("haxe"))
  @mode.define_mode("hxml", (_, _) => {
    @mode.Mode::new(
      "hxml",
      _ => HxmlEditorState(@shared.HxmlState::new()),
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-hxml", @mode.ModeSpec::new("hxml"))
}

///|
fn init {
  register_modes()
}

///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy(share_alignment=true))
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(
    stream.string,
    stream.start,
    stream.pos,
    sol=stream.sol(),
    indentation=() => stream.indentation(),
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, _) {
  Some(self.0.indent(after))
}

///|
priv struct HxmlEditorState(@shared.HxmlState)

///|
impl @mode.ModeState for HxmlEditorState with fn copy(self) {
  HxmlEditorState(self.0.copy())
}

///|
impl @mode.ModeState for HxmlEditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(
    stream.string,
    stream.start,
    stream.pos,
    sol=stream.sol(),
  )
  stream.pos = end
  style
}
