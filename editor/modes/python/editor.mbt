///|
priv struct EditorState(@shared.State)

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
fn regexp_matcher(re : @js.RegExp) -> @shared.Matcher {
  let flags = re.flags()
  let anchored = @js.RegExp::new(
    re.source(),
    flags=if flags.contains_code_unit('y') { flags } else { flags + "y" },
  )
  (line, pos) => {
    anchored.set_last_index(0)
    let tail = @js.str_slice(line, pos, line.length())
    match anchored.exec(tail) {
      Some(m) if m.index == 0 => Some(m.text().length())
      _ => None
    }
  }
}

///|
extern "js" fn is_regexp(value : @js.JsVal) -> Bool =
  #| value => {
  #|   try {
  #|     Object.getOwnPropertyDescriptor(RegExp.prototype, "source").get.call(value)
  #|     return true
  #|   } catch { return false }
  #| }

///|
fn pattern(spec : @mode.ModeSpec, key : String) -> @shared.Matcher? {
  match spec.get(key) {
    Some(String(s)) => Some(regexp_matcher(@js.RegExp::new(s)))
    Some(v) =>
      match @mode.foreign_value(v) {
        Some(raw) if is_regexp(raw) =>
          Some(regexp_matcher(@js.RegExp::from_jsval(raw)))
        _ => None
      }
    None => None
  }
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
/// Create a browser Python mode with CodeMirror's options for indentation,
/// string errors, regular expression overrides, and additional word patterns.
pub fn python_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let version = match spec.get("version") {
    Some(Number(n, ..)) => n
    Some(String(s)) => @js.parse_float(s)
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
  let start = @shared.state_factory(
    dialect=if py3 { Python3 } else { Python2 },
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
    word_pattern=words => {
      regexp_matcher(@js.RegExp::new("^((" + words.join(")|(") + "))\\b"))
    },
  )
  @mode.Mode::new(
    "python",
    base => EditorState(start(base)),
    has_indent=true,
    electric_input=@js.RegExp::new(
      "^\\s*([\\}\\]\\)]|else:|elif |except |finally:)$",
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
