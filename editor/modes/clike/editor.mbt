///|
impl @mode.ModeState for Editor with fn get(self, key) {
  self.state.property(key)
}

///|
impl @mode.ModeState for Editor with fn set(self, key, value) {
  self.state.set_property(key, value)
}

///|
#warnings("-unused_value")
let native_keys : Array[String] = [
  "context", "indented", "startOfLine", "prevToken", "typeAtEndOfLine", "cpp11RawStringDelim",
]

///|
impl @mode.ModeState for Editor with fn get_foreign(self, key) {
  self.js.get_foreign(self.state, key)
}

///|
impl @mode.ModeState for Editor with fn set_foreign(self, key, value) {
  self.js.set_foreign(self.state, key, value)
}

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> ((String) -> Bool)? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match foreign_words(j) {
        Some(_) as foreign => foreign
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(w => m.contains(w))
        }
      }
    _ => None
  }
}

///|
fn is_line_terminator(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
fn is_electric_switch(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  let rest = text.unsafe_view(start=i, end=text.length())
  if rest == "{" || rest == "{}" || rest == "}" || rest == "default:" {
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
fn is_electric_brace(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  i + 1 == text.length() && text.code_unit_at(i) is ('{' | '}')
}

///|
let electric_switch_re : @mode.ElectricInput = @mode.ElectricInput::of(
  "^\\s*(?:case .*?:|default:|\\{\\}?|\\})$", is_electric_switch,
)

///|
let electric_brace_re : @mode.ElectricInput = @mode.ElectricInput::of(
  "^\\s*[{}]$", is_electric_brace,
)

///|
/// Create a clike mode. The `dialect` option selects one of the built-in
/// dialects (as the MIME types do); the original's parser options override
/// it.
pub fn clike_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let name = spec.get_string("dialect").unwrap_or("")
  let indent_unit = config.indent_unit
  let hooks = parse_js_hooks(spec)
  let indent_switch = match spec.get("indentSwitch") {
    Some(False) => false
    Some(_) => true
    None => !(name is ("scala" | "kotlin" | "shader" | "ceylon"))
  }
  let enabled = key => spec.get(key).map(_ => spec.get_bool(key))
  let unless_false = key => spec.get(key).map(v => !(v is False))
  let new_state = @shared.editor_state_factory(
    name,
    indent_unit~,
    statement_indent_unit?=spec.get_int("statementIndentUnit"),
    dont_align_calls=spec.get_bool("dontAlignCalls"),
    words=key => spec_words(spec, key),
    units=key => spec_unit_rule(spec, key),
    number?=spec_number_rule(spec, "number"),
    reserved_identifier?=spec_reserved_identifier(spec, "isReservedIdentifier"),
    hook_names?=hooks.map(ClikeJsHandlers::names),
    multi_line_strings?=enabled("multiLineStrings"),
    indent_statements?=unless_false("indentStatements"),
    namespace_separator?=spec.get_string("namespaceSeparator"),
    type_first_definitions?=enabled("typeFirstDefinitions"),
    style_defs?=unless_false("styleDefs"),
    allman_indentation=spec.get_bool("allmanIndentation"),
    dont_indent_statements?=spec_dont_indent_statements(
      spec, "dontIndentStatements",
    ),
  )
  let props : Map[String, Json] = { "fold": Json::string("brace") }
  match name {
    "c"
    | "cpp"
    | "shader"
    | "nesc"
    | "objectivec"
    | "objectivecpp"
    | "squirrel" => props["fold"] = fold_list(["brace", "include"])
    "java" | "ceylon" => props["fold"] = fold_list(["brace", "import"])
    _ => ()
  }
  match name {
    "scala" =>
      props["closeBrackets"] = { "pairs": "()[]{}\"\"", "triples": "\"" }
    "kotlin" | "ceylon" => props["closeBrackets"] = { "triples": "\"" }
    _ => ()
  }
  @mode.Mode::new(
    "clike",
    basecolumn => {
      let e : Editor = {
        state: new_state(basecolumn),
        js: ClikeJsState::new(hooks),
      }
      e
    },
    has_indent=true,
    electric_input=if indent_switch {
      electric_switch_re
    } else {
      electric_brace_re
    },
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment="//",
    props~,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("clike", clike_mode)
  register_php()
  register_dart()
  for entry in dialect_mimes {
    let (name, mimes) = entry
    let hint_words = @shared.hint_words(name).collect()
    let options : Map[String, Json] = { "dialect": Json::string(name) }
    if hint_words.length() > 0 {
      options["helperType"] = Json::string(mimes[0])
      register_hint_words(mimes[0], hint_words)
    }
    for mime in mimes {
      @mode.define_mime(mime, { name: "clike", options: options.copy(), })
    }
  }
}

///|
fn init {
  register()
}

///|
fn register_php() -> Unit {
  register_hint_words("php", @shared.hint_words("php").collect())
  register_php_word_chars()
  @mode.define_mime("text/x-php", {
    name: "clike",
    options: {
      "dialect": Json::string("php"),
      "helperType": Json::string("php"),
    },
  })
}

///|
fn register_dart() -> Unit {
  register_hint_words("application/dart", @shared.hint_words("dart").collect())
  @mode.define_mime("application/dart", {
    name: "clike",
    options: { "dialect": Json::string("dart") },
  })
  // This is needed to make loading through meta.js work.
  @mode.define_mode("dart", (config, _) => {
    @mode.get_mode(config, @mode.ModeSpec::new("application/dart"))
  })
}

///|
priv struct Editor {
  state : State
  js : ClikeJsState
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), js: self.js.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, editor) {
  let hook = if self.js.has_hook() {
    Some((ev, start, pos) => self.js.call_hook(self, editor, ev, start, pos))
  } else {
    None
  }
  let (start, pos, style) = self.state.read_code_unit(
    editor.string,
    editor.start,
    editor.pos,
    whitespace_start=end => {
      let mut i = end
      while i > 0 && @tokenizer.is_space(editor.string[i - 1]) {
        i -= 1
      }
      i
    },
    line_start=editor.line_start,
    slice=(a, b) => @mode.str_slice(editor.string, a, b),
    indentation=() => editor.indentation(),
    column=() => editor.column(),
    hook?,
  )
  editor.pos = pos
  editor.start = start
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  self.state.indent_hint(text_after)
}

///|
fn fold_list(names : Array[String]) -> Json {
  Json::array(names.map(n => Json::string(n)))
}

// ---- Grammars -----------------------------------------------------------------

///|
/// The MIME types of each dialect.
let dialect_mimes : Array[(String, Array[String])] = [
  ("c", ["text/x-csrc", "text/x-c", "text/x-chdr"]),
  ("cpp", ["text/x-c++src", "text/x-c++hdr"]),
  ("java", ["text/x-java"]),
  ("csharp", ["text/x-csharp"]),
  ("scala", ["text/x-scala"]),
  ("kotlin", ["text/x-kotlin"]),
  ("shader", ["x-shader/x-vertex", "x-shader/x-fragment"]),
  ("nesc", ["text/x-nesc"]),
  ("objectivec", ["text/x-objectivec"]),
  ("objectivecpp", ["text/x-objectivec++"]),
  ("squirrel", ["text/x-squirrel"]),
  ("ceylon", ["text/x-ceylon"]),
]
