///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(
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
impl @mode.ModeState for EditorState with fn indent(self, text_after, full_line) {
  self.0.indent(text_after, full_line~)
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.get_property_for_editor(key)
}

///|
impl @mode.ModeState for EditorState with fn set(self, key, v) {
  self.0.set_property(key, v)
}

///|
fn is_electric_input(text : String) -> Bool {
  let len = text.length()
  guard len >= 4 && text.code_unit_at(len - 1) == '>' else { return false }
  let mut i = len - 1
  while i > 0 {
    let c = text.code_unit_at(i - 1)
    if @tokenizer.is_space(c) ||
      c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | ':') {
      i -= 1
    } else {
      break
    }
  }
  i < len - 1 &&
  i >= 2 &&
  text.code_unit_at(i - 2) == '<' &&
  text.code_unit_at(i - 1) == '/'
}

///|
/// Create an XML (or HTML, with `htmlMode`) mode.
pub fn xml_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let template = @shared.State::new(
    options=spec.options,
    indent_unit=config.indent_unit,
  )
  let html = spec.get_bool("htmlMode")
  let m = @mode.Mode::new(
    "xml",
    base => EditorState(template.start_for_editor(base_indent=base)),
    has_indent=true,
    electric_input=@mode.ElectricInput::of(
      "<\\/[\\s\\w:]+>$", is_electric_input,
    ),
    block_comment_start="<!--",
    block_comment_end="-->",
    helper_type=if html { "html" } else { "xml" },
    props={ "configuration": Json::string(if html { "html" } else { "xml" }) },
  )
  m.funcs["xmlCurrentTag"] = st => {
    match st.get("tagName") {
      String(name) =>
        { "name": Json::string(name), "close": Json::boolean(false) }
      _ => Json::null()
    }
  }
  m.funcs["xmlCurrentContext"] = st => st.get("contextTags")
  m.funcs["skipAttribute"] = st => st.get("skipAttribute")
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xml", xml_mode)
  @mode.define_mime("text/xml", @mode.ModeSpec::new("xml"))
  @mode.define_mime("application/xml", @mode.ModeSpec::new("xml"))
  if @mode.mime_spec("text/html") is None {
    @mode.define_mime(
      "text/html",
      @mode.ModeSpec::new("xml", options={ "htmlMode": Json::boolean(true) }),
    )
  }
}

///|
fn init {
  register()
}
