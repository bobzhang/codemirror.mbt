///|
using @js {type JsVal}

///|
fn Ctx::to_json(self : Ctx) -> Json {
  let o : Map[String, Json] = {
    "indented": Json::number(self.indented.to_double()),
    "column": Json::number(self.column.to_double()),
    "type": Json::string(self.type_),
    "info": match self.info {
      Some(s) => Json::string(s)
      None => Json::null()
    },
    "align": match self.align {
      Some(b) => Json::boolean(b)
      None => Json::null()
    },
    "prev": match self.prev {
      Some(p) => p.to_json()
      None => Json::null()
    },
  }
  Json::object(o)
}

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
  match key {
    "tokenize" =>
      match self.state.tokenize {
        None => Json::null()
        Some(_) => Json::string("tokenize")
      }
    "__cmClikeAtTop" => Json::boolean(self.state.at_top())
    "context" => self.state.context.to_json()
    "indented" => Json::number(self.state.indented.to_double())
    "startOfLine" => Json::boolean(self.state.start_of_line)
    "prevToken" =>
      match self.state.prev_token {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    "typeAtEndOfLine" => Json::boolean(self.state.type_at_end_of_line)
    "cpp11RawStringDelim" => Json::string(self.state.cpp11_raw_string_delim)
    "tokStack" => {
      let a = []
      for e in self.state.tok_stack {
        a.push(Json::string(e.0))
        a.push(Json::number(e.1.to_double()))
      }
      Json::array(a)
    }
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for Editor with fn set(self, key, value) {
  match (key, value) {
    ("indented", Number(n, ..)) => self.state.indented = n.to_int()
    ("startOfLine", True) => self.state.start_of_line = true
    ("startOfLine", False) => self.state.start_of_line = false
    ("prevToken", String(s)) => self.state.prev_token = Some(s)
    ("prevToken", Null) => self.state.prev_token = None
    ("typeAtEndOfLine", v) => self.state.type_at_end_of_line = v is True
    ("cpp11RawStringDelim", String(s)) => self.state.cpp11_raw_string_delim = s
    _ => ()
  }
}

///|
let native_keys : Array[String] = [
  "context", "indented", "startOfLine", "prevToken", "typeAtEndOfLine", "cpp11RawStringDelim",
]

///|
impl @mode.ModeState for Editor with fn get_foreign(self, key) {
  if key == "tokenize" {
    return match self.state.tokenize {
      Some(External) => self.continuation
      _ => None
    }
  }
  if native_keys.contains(key) {
    return None
  }
  match self.extra {
    Some(e) => Some(e.get(key))
    None => Some(JsVal::undefined())
  }
}

///|
impl @mode.ModeState for Editor with fn set_foreign(self, key, value) {
  if key == "tokenize" {
    self.state.tokenize = if value.is_function() {
      self.continuation = Some(value)
      Some(External)
    } else {
      self.continuation = None
      None
    }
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
fn spec_words(spec : @mode.ModeSpec, key : String) -> Words? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) =>
          Some(
            Pred(word => {
              if v.is_function() {
                v.call1(JsVal::from_string(word)).truthy()
              } else {
                prop_is_enumerable(v, word)
              }
            }),
          )
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(Set(m))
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
let electric_switch_re : @js.RegExp = @js.RegExp::new(
  "^\\s*(?:case .*?:|default:|\\{\\}?|\\})$",
)

///|
let electric_brace_re : @js.RegExp = @js.RegExp::new("^\\s*[{}]$")

///|
/// Create a clike mode. The `dialect` option selects one of the built-in
/// dialects (as the MIME types do); the original's parser options override
/// it.
pub fn clike_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let name = spec.get_string("dialect").unwrap_or("")
  let d = dialects.get(name).unwrap_or_else(() => dialect())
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
  let conf : Conf = {
    indent_unit,
    statement_indent_unit: match spec.get_int("statementIndentUnit") {
      Some(n) if n != 0 => n
      _ => indent_unit
    },
    dont_align_calls: spec.get_bool("dontAlignCalls"),
    keywords: spec_words(spec, "keywords").unwrap_or(d.keywords),
    types: spec_words(spec, "types").unwrap_or(d.types),
    builtin: spec_words(spec, "builtin").unwrap_or(d.builtin),
    block_keywords: spec_words(spec, "blockKeywords").unwrap_or(
      d.block_keywords,
    ),
    def_keywords: spec_words(spec, "defKeywords").unwrap_or(d.def_keywords),
    atoms: spec_words(spec, "atoms").unwrap_or(d.atoms),
    hooks: match hooks {
      Some((rules, _)) => rules
      None => d.hooks
    },
    multi_line_strings: spec.get_bool(
      "multiLineStrings",
      default=d.multi_line_strings,
    ),
    indent_statements: match spec.get("indentStatements") {
      Some(False) => false
      Some(_) => true
      None => d.indent_statements
    },
    namespace_separator: match spec.get_string("namespaceSeparator") {
      Some(s) => Some(s)
      None => d.namespace_separator
    },
    is_punctuation_char: spec_regexp(spec, "isPunctuationChar")
    .map(unit_rule)
    .unwrap_or(d.is_punctuation_char),
    number_start: spec_regexp(spec, "numberStart")
    .map(unit_rule)
    .unwrap_or(d.number_start),
    number: spec_regexp(spec, "number").map(number_rule).unwrap_or(d.number),
    is_operator_char: spec_regexp(spec, "isOperatorChar")
    .map(unit_rule)
    .unwrap_or(d.is_operator_char),
    is_identifier_char: spec_regexp(spec, "isIdentifierChar")
    .map(unit_rule)
    .unwrap_or(d.is_identifier_char),
    is_reserved_identifier: match spec_function(spec, "isReservedIdentifier") {
      Some(f) => Some(w => f.call1(JsVal::from_string(w)).truthy())
      None => d.is_reserved_identifier
    },
    type_first_definitions: spec.get_bool(
      "typeFirstDefinitions",
      default=d.type_first_definitions,
    ),
    style_defs: match spec.get("styleDefs") {
      Some(False) => false
      Some(_) => true
      None => d.style_defs
    },
    allman_indentation: spec.get_bool("allmanIndentation"),
    dont_indent_statements: match spec_regexp(spec, "dontIndentStatements") {
      Some(re) => Some(s => re.matches(s))
      None => d.dont_indent_statements
    },
    cur_punc: None,
    is_def_keyword: false,
  }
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
        state: new_state(conf, basecolumn, ceylon_editor_resume),
        handlers: hooks.map(h => h.1),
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
    let d = dialects[name]
    let hint_words = []
    hint_words.append(d.keywords.list())
    hint_words.append(d.types.list())
    hint_words.append(d.builtin.list())
    hint_words.append(d.atoms.list())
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
  for list in [php_keywords, php_atoms, php_builtin] {
    for w in @js.str_split(list, " ") {
      hint.push(JsVal::from_string(w))
    }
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
  for list in [dart_keywords, dart_atoms, dart_builtins] {
    for w in @js.str_split(list, " ") {
      hint.push(JsVal::from_string(w))
    }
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
fn unit_rule(re : @js.RegExp) -> UnitRule {
  (line, pos) => re.matches(@js.str_char_at(line, pos))
}

///|
fn number_rule(re : @js.RegExp) -> Matcher {
  (line, pos) => {
    match re.match_str(@js.str_slice(line, pos, line.length())) {
      Some(m) if m.index <= 0 => Some(m.text().length())
      _ => None
    }
  }
}

///|
fn editor_hooks(obj : JsVal) -> (Hooks, Map[String, JsVal]) {
  let handlers = Map([])
  let chars : Map[String, (Cursor, State) -> String??] = Map([])
  let mut token : ((Cursor, State, String?) -> String??)? = None
  for key in obj.keys() {
    let f = obj.get(key)
    if !f.is_function() || key == "indent" {
      continue
    }
    handlers[key] = f
    if key == "token" {
      token = Some((c, _, style) => c.dispatch(After(style)))
    } else {
      chars[key] = (c, _) => c.dispatch(Character(key))
    }
  }
  ({ chars, token, indent: None, }, handlers)
}

///|
fn Editor::call_hook(
  self : Editor,
  editor : @mode.StringStream,
  stream : Cursor,
  call : Call,
) -> String?? {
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
  guard f is Some(handler) else { return None }
  editor.pos = stream.pos
  editor.start = stream.start
  let value = @mode.call_foreign(handler, editor, self, args)
  stream.pos = editor.pos
  stream.start = editor.start
  match call {
    Character(_) if value.is_bool() && !value.as_bool() => None
    After(_) if value.is_undefined() => None
    _ => Some(style_of_js(value))
  }
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: self.state.fork(), extra: self.extra.map(@js.copy_props), }
}

///|
impl @mode.ModeState for Editor with fn token(self, editor) {
  let c : Cursor = {
    line: editor.string,
    physical: editor.string[:],
    whitespace_start: end => {
      let mut i = end
      while i > 0 && @tokenizer.is_space(editor.string[i - 1]) {
        i -= 1
      }
      i
    },
    start: editor.start,
    pos: editor.pos,
    line_start: editor.line_start,
    slice: (a, b) => @js.str_slice(editor.string, a, b),
    indentation: () => editor.indentation(),
    column: () => editor.column(),
    hook: if self.handlers is Some(_) || self.continuation is Some(_) {
      Some((cursor, ev) => self.call_hook(editor, cursor, ev))
    } else {
      None
    },
  }
  let style = self.state.read(c)
  editor.pos = c.pos
  editor.start = c.start
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  self.state.indent_hint(text_after)
}

///|
// The original editor dialect shares this continuation across mode instances.
let ceylon_editor_resume : Ref[Tok?] = Ref(None)

///|
fn Words::list(self : Words) -> Array[String] {
  match self {
    Set(m) => m.keys().collect()
    _ => []
  }
}

///|
fn State::fork(self : State) -> State {
  {
    ..self,
    tok_stack: self.tok_stack.copy(),
    interpolation_stack: self.interpolation_stack.copy(),
  }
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
