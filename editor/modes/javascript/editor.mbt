///|
priv struct EditorState(@shared.EditorState)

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
    line_start=stream.line_start,
    indentation=() => stream.indentation(),
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, _) {
  self.0.indentation(after)
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.property(key)
}

///|
fn is_line_terminator(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
fn is_electric_input(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  let rest = text.unsafe_view(start=i, end=text.length())
  if rest == "{" || rest == "}" || rest == "default:" {
    return true
  }
  if rest.has_prefix("case ") && rest.has_suffix(":") {
    for j in 5..<(rest.length() - 1) {
      if is_line_terminator(rest.code_unit_at(j)) {
        return false
      }
    }
    return true
  }
  false
}

///|
/// Create a JavaScript mode. Options: `json`, `jsonld`, `typescript`,
/// `statementIndent`, `trackScope`, `doubleIndentSwitch`, `wordCharacters`
/// (a regexp source).
pub fn javascript_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let jsonld = spec.get_bool("jsonld")
  let json = spec.get_bool("json") || jsonld
  let dialect : Dialect = if spec.get_bool("typescript") {
    TypeScript
  } else if jsonld {
    JsonLd
  } else if json {
    Json
  } else {
    JavaScript
  }
  let start = @shared.editor_factory(
    dialect~,
    indent_unit=config.indent_unit,
    statement_indent?=spec.get_int("statementIndent"),
    track_scope=spec.get_bool("trackScope", default=true),
    double_indent_switch=spec.get_bool("doubleIndentSwitch", default=true),
    json~,
    jsonld~,
    word_at?=word_at_option(spec),
  )
  let m = @mode.Mode::new(
    "javascript",
    base => EditorState(start(base)),
    has_indent=true,
    electric_input=@mode.ElectricInput::of(
      "^\\s*(?:case .*?:|default:|\\{|\\})$", is_electric_input,
    ),
    block_comment_start?=if json { None } else { Some("/*") },
    block_comment_end?=if json { None } else { Some("*/") },
    block_comment_continue?=if json { None } else { Some(" * ") },
    line_comment?=if json { None } else { Some("//") },
    helper_type=if json { "json" } else { "javascript" },
    props={
      "fold": Json::string("brace"),
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "jsonldMode": Json::boolean(jsonld),
      "jsonMode": Json::boolean(json),
    },
  )
  m.funcs["skipExpression"] = st => st.get("skipExpression")
  m.stream_funcs["expressionAllowed"] = (stream, st) => {
    Json::boolean(
      (
        st.get("tokenizeIsBase") is True &&
        (match st.get("lastType") {
          String(t) => @shared.allows_expression(t)
          _ => false
        })
      ) ||
      (
        st.get("lastType") == Json::string("quasi") &&
        @shared.follows_quasi_brace(stream.string, stream.pos)
      ),
    )
  }
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("javascript", javascript_mode)
  register_js_helpers()
  for
    mime in [
      "text/javascript", "text/ecmascript", "application/javascript", "application/x-javascript",
      "application/ecmascript",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("javascript"))
  }
  for
    mime in [
      "application/json", "application/x-json", "application/manifest+json",
    ] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "json": true }),
    )
  }
  @mode.define_mime(
    "application/ld+json",
    @mode.ModeSpec::new("javascript", options={ "jsonld": true }),
  )
  for mime in ["text/typescript", "application/typescript"] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "typescript": true }),
    )
  }
}

///|
fn init {
  register()
}
