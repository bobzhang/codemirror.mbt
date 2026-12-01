///|
pub fn register() -> Unit {
  @mode.define_mode("verilog", (config, spec) => {
    let disabled = []
    if spec.get("noIndentKeywords") is Some(Array(a)) {
      for k in a {
        if k is String(w) {
          disabled.push(w)
        }
      }
    }
    let template = @shared.State::new(
      indent_unit=config.indent_unit,
      statement_indent_unit=spec.get_int("statementIndentUnit").unwrap_or(0),
      dont_align_calls=spec.get_bool("dontAlignCalls"),
      compiler_directives_use_regular_indentation=spec.get_bool(
        "compilerDirectivesUseRegularIndentation",
      ),
      multi_line_strings=spec.get_bool("multiLineStrings"),
      tlv=spec.get_string("dialect") == Some("tlv"),
      no_indent_keywords=disabled,
    )
    let electric_input = @mode.ElectricInput::new(
      "[{}()\\[\\]]|(" + template.closing_keywords().join("|") + ")$",
    )
    @mode.Mode::new(
      "verilog",
      basecolumn => EditorState(template.fresh(basecolumn)),
      has_indent=true,
      electric_input~,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-verilog", @mode.ModeSpec::new("verilog"))
  @mode.define_mime("text/x-systemverilog", @mode.ModeSpec::new("verilog"))
  @mode.define_mime("text/x-tlv", {
    name: "verilog",
    options: { "dialect": Json::string("tlv") },
  })
}

///|
fn init {
  register()
}

///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, s) {
  let (end, style) = self.0.read_raw(
    s.string,
    s.start,
    s.pos,
    origin=s.line_start,
    indentation=() => s.indentation(),
    column=() => s.column(),
  )
  s.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, _) {
  self.0.indent(after)
}
