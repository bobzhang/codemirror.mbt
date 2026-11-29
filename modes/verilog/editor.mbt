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
    let open_close = closing_words(disabled)
    // Reindentation should occur on any bracket char: {}()[] or on a match
    // of any of the block closing keywords, at the end of a line
    let all_closings = []
    for _, v in open_close {
      all_closings.append(@js.str_split(v, ";"))
    }
    let electric_input = @js.RegExp::new(
      "[{}()\\[\\]]|(" + all_closings.join("|") + ")$",
    )
    let indent_unit = config.indent_unit
    let conf : Conf = {
      indent_unit,
      statement_indent_unit: match spec.get_int("statementIndentUnit") {
        Some(n) if n != 0 => n
        _ => indent_unit
      },
      dont_align_calls: spec.get_bool("dontAlignCalls"),
      compiler_directives_use_regular_indentation: spec.get_bool(
        "compilerDirectivesUseRegularIndentation",
      ),
      multi_line_strings: spec.get_bool("multiLineStrings"),
      open_close,
      tlv: spec.get_string("dialect") == Some("tlv"),
    }
    @mode.Mode::new(
      "verilog",
      basecolumn => initial(conf, basecolumn),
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
impl @mode.ModeState for State with fn copy(self) {
  { ..self, tlv_indentation_style: self.tlv_indentation_style.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let c : Cursor = {
    punc: None,
    word: None,
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
    origin: stream.line_start,
    column: () => stream.column(),
    indentation: () => stream.indentation(),
  }
  let k = self.read(c)
  stream.pos = c.pos
  k
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  self.indent(after)
}
