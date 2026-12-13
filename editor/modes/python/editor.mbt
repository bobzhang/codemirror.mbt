///|
priv struct EditorState(@shared.EditorState)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, editor) {
  let (end, style) = self.0.read_raw(
    editor.string,
    editor.start,
    editor.pos,
    line_start=editor.line_start,
    indentation=() => editor.indentation(),
    column=() => editor.column(),
  )
  editor.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _) {
  self.0.indentation(text_after)
}

///|
fn extra_words(spec : @mode.ModeSpec, key : String) -> Array[String] {
  match spec.get(key) {
    Some(Array(a)) =>
      a.filter_map(x => if x is String(s) { Some(s) } else { None })
    _ => []
  }
}

///|
fn is_electric_input(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  let rest = text.unsafe_view(start=i, end=text.length())
  rest == "}" ||
  rest == "]" ||
  rest == ")" ||
  rest == "else:" ||
  rest == "elif " ||
  rest == "except " ||
  rest == "finally:"
}

///|
/// Create a browser Python mode with CodeMirror's options for indentation,
/// string errors, regular expression overrides, and additional word patterns.
pub fn python_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let version = match spec.get("version") {
    Some(Number(n, ..)) => n
    Some(String(s)) => parse_version(s)
    _ => 3.0
  }
  let py3 = !(version < 3.0)
  let ops = []
  for
    key in [
      "singleOperators", "doubleOperators", "doubleDelimiters", "tripleDelimiters",
    ] {
    if pattern(spec, key) is Some(p) {
      ops.push(p)
    }
  }
  let start = @shared.editor_factory(
    py3~,
    indent_unit=config.indent_unit,
    hanging_indent=spec.get_int("hangingIndent").unwrap_or(config.indent_unit),
    single_line_string_errors=spec.get_bool("singleLineStringErrors"),
    leading_operators=ops,
    operator?=pattern(spec, "operators"),
    delimiters?=match pattern(spec, "delimiters") {
      Some(_) as rule => rule
      None => pattern(spec, "singleDelimiters")
    },
    identifiers?=pattern(spec, "identifiers"),
    extra_keywords=extra_words(spec, "extra_keywords"),
    extra_builtins=extra_words(spec, "extra_builtins"),
    word_pattern~,
  )
  @mode.Mode::new(
    "python",
    base => EditorState(start(base)),
    has_indent=true,
    electric_input=@mode.ElectricInput::of(
      "^\\s*([\\}\\]\\)]|else:|elif |except |finally:)$", is_electric_input,
    ),
    line_comment="#",
    props={
      "fold": Json::string("indent"),
      "closeBrackets": { "triples": Json::string("'\"") },
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("python", python_mode)
  @mode.define_mime("text/x-python", @mode.ModeSpec::new("python"))
  @mode.define_mime(
    "text/x-cython",
    @mode.ModeSpec::new("python", options={
      "extra_keywords": Json::array(
        @shared.cython_extra_words().map(Json::string).collect(),
      ),
    }),
  )
}

///|
fn init {
  register()
}
