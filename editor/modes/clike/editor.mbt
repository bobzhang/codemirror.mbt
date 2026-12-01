///|
using @js {type JsVal}

///|
extern "js" fn prop_is_enumerable(o : JsVal, k : String) -> Bool = "(o, k) => Object.prototype.propertyIsEnumerable.call(o, k)"

///|
fn style_of_js(v : JsVal) -> String? {
  if v.is_nullish() || (v.is_bool() && !v.as_bool()) {
    None
  } else {
    Some(v.as_string())
  }
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  self.state.property(key)
}

///|
impl @mode.ModeState for Editor with fn set(self, key, value) {
  self.state.set_property(key, value)
}

///|
let native_keys : Array[String] = [
  "context", "indented", "startOfLine", "prevToken", "typeAtEndOfLine", "cpp11RawStringDelim",
]

///|
impl @mode.ModeState for Editor with fn get_foreign(self, key) {
  if key == "tokenize" {
    return if self.state.has_continuation() {
      self.continuation.map(@mode.Foreign::from_jsval)
    } else {
      None
    }
  }
  if native_keys.contains(key) {
    return None
  }
  match self.extra {
    Some(e) => Some(@mode.Foreign::from_jsval(e.get(key)))
    None => Some(@mode.Foreign::from_jsval(JsVal::undefined()))
  }
}

///|
impl @mode.ModeState for Editor with fn set_foreign(self, key, value) {
  let value = value.to_jsval()
  if key == "tokenize" {
    let active = value.is_function()
    self.state.set_continuation(active)
    self.continuation = if active { Some(value) } else { None }
    return true
  }
  if native_keys.contains(key) {
    return false
  }
  let e = match self.extra {
    Some(e) => e
    None => {
      let e = JsVal::object()
      self.extra = Some(e)
      e
    }
  }
  e.set(key, value)
  true
}

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> ((String) -> Bool)? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) =>
          Some(word => {
            if v.is_function() {
              v.call1(JsVal::from_string(word)).truthy()
            } else {
              prop_is_enumerable(v, word)
            }
          })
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
fn spec_regexp(spec : @mode.ModeSpec, key : String) -> @js.RegExp? {
  match spec.get(key) {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_regexp() => Some(@js.RegExp::from_jsval(v))
        _ => None
      }
    None => None
  }
}

///|
fn spec_function(spec : @mode.ModeSpec, key : String) -> JsVal? {
  match spec.get(key) {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_function() => Some(v)
        _ => None
      }
    None => None
  }
}

///|
let electric_switch_re : @mode.ElectricInput = @mode.ElectricInput::new(
  "^\\s*(?:case .*?:|default:|\\{\\}?|\\})$",
)

///|
let electric_brace_re : @mode.ElectricInput = @mode.ElectricInput::new(
  "^\\s*[{}]$",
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
  let hooks = match spec.get("hooks") {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(obj) => Some(editor_hooks(obj))
        None => None
      }
    None => None
  }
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
    units=key => spec_regexp(spec, key).map(unit_rule),
    number?=spec_regexp(spec, "number").map(number_rule),
    reserved_identifier?=spec_function(spec, "isReservedIdentifier").map(f => {
      w => f.call1(JsVal::from_string(w)).truthy()
    }),
    hook_names?=hooks.map(m => m.keys().collect()),
    multi_line_strings?=enabled("multiLineStrings"),
    indent_statements?=unless_false("indentStatements"),
    namespace_separator?=spec.get_string("namespaceSeparator"),
    type_first_definitions?=enabled("typeFirstDefinitions"),
    style_defs?=unless_false("styleDefs"),
    allman_indentation=spec.get_bool("allmanIndentation"),
    dont_indent_statements?=spec_regexp(spec, "dontIndentStatements").map(re => {
      s => re.matches(s)
    }),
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
        handlers: hooks,
        continuation: None,
        extra: None,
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
      let arr = JsVal::array()
      for w in hint_words {
        arr.push(JsVal::from_string(w))
      }
      @mode.register_helper("hintWords", mimes[0], arr)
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
  let hint = JsVal::array()
  for w in @shared.hint_words("php") {
    hint.push(JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "php", hint)
  @mode.register_helper(
    "wordChars",
    "php",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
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
  let hint = JsVal::array()
  for w in @shared.hint_words("dart") {
    hint.push(JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "application/dart", hint)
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
  handlers : Map[String, JsVal]?
  mut continuation : JsVal?
  mut extra : JsVal?
}

///|
fn unit_rule(re : @js.RegExp) -> (String, Int32) -> Bool {
  (line, pos) => re.matches(@js.str_char_at(line, pos))
}

///|
fn number_rule(re : @js.RegExp) -> (String, Int32) -> Int32? {
  (line, pos) => {
    match re.match_str(@js.str_slice(line, pos, line.length())) {
      Some(m) if m.index <= 0 => Some(m.text().length())
      _ => None
    }
  }
}

///|
fn editor_hooks(obj : JsVal) -> Map[String, JsVal] {
  let handlers = Map([])
  for key in obj.keys() {
    let f = obj.get(key)
    if f.is_function() && key != "indent" {
      handlers[key] = f
    }
  }
  handlers
}

///|
fn Editor::call_hook(
  self : Editor,
  editor : @mode.StringStream,
  call : @shared.HookCall,
  start : Int32,
  pos : Int32,
) -> (Int32, Int32, String??) {
  let (f, args) = match call {
    Resume => (self.continuation, [])
    Character(key) => (self.handlers.bind(m => m.get(key)), [])
    After(style) =>
      (
        self.handlers.bind(m => m.get("token")),
        [
          match style {
            Some(s) => JsVal::from_string(s)
            None => JsVal::null()
          },
        ],
      )
  }
  guard f is Some(handler) else { return (start, pos, None) }
  editor.pos = pos
  editor.start = start
  let value = @mode.call_foreign(handler, editor, self, args)
  let style = match call {
    Character(_) if value.is_bool() && !value.as_bool() => None
    After(_) if value.is_undefined() => None
    _ => Some(style_of_js(value))
  }
  (editor.start, editor.pos, style)
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  {
    ..self,
    state: self.state.copy_for_editor(),
    extra: self.extra.map(@js.copy_props),
  }
}

///|
impl @mode.ModeState for Editor with fn token(self, editor) {
  let hook = if self.handlers is Some(_) || self.continuation is Some(_) {
    Some((ev, start, pos) => self.call_hook(editor, ev, start, pos))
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
    slice=(a, b) => @js.str_slice(editor.string, a, b),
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
