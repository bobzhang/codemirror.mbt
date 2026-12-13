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
priv struct ClikeJsHandlers(Map[String, JsVal])

///|
fn ClikeJsHandlers::names(self : ClikeJsHandlers) -> Array[String] {
  self.0.keys().collect()
}

///|
priv struct ClikeJsState {
  handlers : ClikeJsHandlers?
  mut continuation : JsVal?
  mut extra : JsVal?
}

///|
fn ClikeJsState::new(handlers : ClikeJsHandlers?) -> ClikeJsState {
  { handlers, continuation: None, extra: None, }
}

///|
fn ClikeJsState::copy(self : ClikeJsState) -> ClikeJsState {
  { ..self, extra: self.extra.map(@js.copy_props), }
}

///|
fn ClikeJsState::has_hook(self : ClikeJsState) -> Bool {
  self.handlers is Some(_) || self.continuation is Some(_)
}

///|
let native_keys : Array[String] = [
  "context", "indented", "startOfLine", "prevToken", "typeAtEndOfLine", "cpp11RawStringDelim",
]

///|
fn ClikeJsState::get_foreign(
  self : ClikeJsState,
  state : State,
  key : String,
) -> @mode.Foreign? {
  if key == "tokenize" {
    return if state.has_continuation() {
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
fn ClikeJsState::set_foreign(
  self : ClikeJsState,
  state : State,
  key : String,
  value : @mode.Foreign,
) -> Bool {
  let value = value.to_jsval()
  if key == "tokenize" {
    let active = value.is_function()
    state.set_continuation(active)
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
fn ClikeJsState::call_hook(
  self : ClikeJsState,
  owner : Editor,
  editor : @mode.StringStream,
  call : @shared.HookCall,
  start : Int32,
  pos : Int32,
) -> (Int32, Int32, String??) {
  let (f, args) = match call {
    Resume => (self.continuation, [])
    Character(key) => (self.handlers.bind(m => m.0.get(key)), [])
    After(style) =>
      (
        self.handlers.bind(m => m.0.get("token")),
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
  let value = @mode.call_foreign(handler, editor, owner, args)
  let style = match call {
    Character(_) if value.is_bool() && !value.as_bool() => None
    After(_) if value.is_undefined() => None
    _ => Some(style_of_js(value))
  }
  (editor.start, editor.pos, style)
}

///|
fn foreign_words(j : Json) -> ((String) -> Bool)? {
  match @mode.foreign_value(j) {
    Some(v) =>
      Some(word => {
        if v.is_function() {
          v.call1(JsVal::from_string(word)).truthy()
        } else {
          prop_is_enumerable(v, word)
        }
      })
    None => None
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
fn spec_unit_rule(
  spec : @mode.ModeSpec,
  key : String,
) -> ((String, Int32) -> Bool)? {
  spec_regexp(spec, key).map(unit_rule)
}

///|
fn spec_number_rule(
  spec : @mode.ModeSpec,
  key : String,
) -> ((String, Int32) -> Int32?)? {
  spec_regexp(spec, key).map(number_rule)
}

///|
fn spec_reserved_identifier(
  spec : @mode.ModeSpec,
  key : String,
) -> ((String) -> Bool)? {
  spec_function(spec, key).map(f => w => f.call1(JsVal::from_string(w)).truthy())
}

///|
fn spec_dont_indent_statements(
  spec : @mode.ModeSpec,
  key : String,
) -> ((String) -> Bool)? {
  spec_regexp(spec, key).map(re => s => re.matches(s))
}

///|
fn editor_hooks(obj : JsVal) -> ClikeJsHandlers {
  let handlers = Map([])
  for key in obj.keys() {
    let f = obj.get(key)
    if f.is_function() && key != "indent" {
      handlers[key] = f
    }
  }
  ClikeJsHandlers(handlers)
}

///|
fn parse_js_hooks(spec : @mode.ModeSpec) -> ClikeJsHandlers? {
  match spec.get("hooks") {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(obj) => Some(editor_hooks(obj))
        None => None
      }
    None => None
  }
}

///|
fn register_hint_words(helper_type : String, words : Array[String]) -> Unit {
  let arr = JsVal::array()
  for w in words {
    arr.push(JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", helper_type, arr)
}

///|
fn register_php_word_chars() -> Unit {
  @mode.register_helper(
    "wordChars",
    "php",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
}
