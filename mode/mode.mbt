// The mode interface and mode registry.

///|
/// The parse state of a mode. A mode's tokenizer, indenter and other
/// state-dependent operations are methods on its state type.
pub(open) trait ModeState {
  /// Produce an independent copy of the state.
  fn copy(Self) -> &ModeState
  /// Shallow-copy an array stored as a field of an enclosing editor mode.
  /// Other child states are shared by CodeMirror's default object copy.
  fn copy_array_field(Self) -> &ModeState? = _
  /// Read one token from the stream, advancing it, and return its style.
  fn token(Self, StringStream) -> String?
  /// Called for blank lines. Returns an optional line style.
  fn blank_line(Self) -> String? = _
  /// Compute indentation for a line starting with `text_after`.
  /// `None` means the mode cannot determine indentation (CodeMirror.Pass).
  fn indent(Self, String, String) -> Int32? = _
  /// For modes that nest other modes: the innermost mode and state.
  fn inner_mode(Self) -> (Mode, &ModeState)? = _
  /// Inspect a named field of the state, for addons that need it.
  fn get(Self, String) -> Json = _
  /// Update a named field of the state (for foreign code that writes state).
  fn set(Self, String, Json) -> Unit = _
  /// Read a field holding a JavaScript value (such as a tokenizer function
  /// installed by a JavaScript hook). `None` falls back to `get`.
  fn get_foreign(Self, String) -> @js.JsVal? = _
  /// Store a JavaScript value in a field. Returns false to fall back to
  /// `set`.
  fn set_foreign(Self, String, @js.JsVal) -> Bool = _
}

///|
impl ModeState with fn copy_array_field(_) {
  None
}

///|
impl ModeState with fn get_foreign(_, _) {
  None
}

///|
impl ModeState with fn set_foreign(_, _, _) {
  false
}

///|
impl ModeState with fn set(_, _, _) {

}

///|
impl ModeState with fn blank_line(_) {
  None
}

///|
impl ModeState with fn indent(_, _, _) {
  None
}

///|
impl ModeState with fn inner_mode(_) {
  None
}

///|
impl ModeState with fn get(_, _) {
  Json::null()
}

///|
/// Configuration passed to mode factories (a subset of the editor options).
pub(all) struct ModeConfig {
  indent_unit : Int32
  tab_size : Int32
  /// Any other editor options, by name.
  extra : Map[String, Json]
  resolve_option : ((String) -> Mode?)?
}

///|
pub fn ModeConfig::new(
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 4,
  extra~ : Map[String, Json] = Map([]),
  resolve_option? : (String) -> Mode?,
) -> ModeConfig {
  { indent_unit, tab_size, extra, resolve_option, }
}

///|
/// Resolve an editor option whose value is itself a mode specification.
pub fn ModeConfig::mode_option(self : ModeConfig, name : String) -> Mode? {
  if self.resolve_option is Some(resolve) {
    return resolve(name)
  }
  match self.extra.get(name) {
    None | Some(Null | False) => None
    Some(value) => Some(get_mode(self, ModeSpec::from_json(value)))
  }
}

///|
/// A mode specification: a name plus options.
pub(all) struct ModeSpec {
  name : String
  options : Map[String, Json]
}

///|
pub fn ModeSpec::new(
  name : String,
  options~ : Map[String, Json] = Map([]),
) -> ModeSpec {
  { name, options, }
}

///|
pub fn ModeSpec::get(self : ModeSpec, key : String) -> Json? {
  self.options.get(key)
}

///|
pub fn ModeSpec::get_bool(
  self : ModeSpec,
  key : String,
  default~ : Bool = false,
) -> Bool {
  match self.options.get(key) {
    Some(True) => true
    Some(False) => false
    Some(Null) => false
    Some(Number(n, ..)) => n != 0.0
    Some(String(s)) => s != ""
    Some(_) => true
    None => default
  }
}

///|
pub fn ModeSpec::get_string(self : ModeSpec, key : String) -> String? {
  match self.options.get(key) {
    Some(String(s)) => Some(s)
    _ => None
  }
}

///|
pub fn ModeSpec::get_int(self : ModeSpec, key : String) -> Int32? {
  match self.options.get(key) {
    Some(Number(n, ..)) => Some(n.to_int())
    _ => None
  }
}

///|
/// Parse a mode spec from a JSON value: either a string (name or MIME) or an
/// object with a `name` field.
pub fn ModeSpec::from_json(j : Json) -> ModeSpec {
  match j {
    String(s) => ModeSpec::new(s)
    Object(o) => {
      let options = Map([])
      let mut name = "null"
      for k, v in o {
        if k == "name" {
          if v is String(s) {
            name = s
          }
        } else {
          options[k] = v
        }
      }
      { name, options, }
    }
    _ => ModeSpec::new("null")
  }
}

///|
pub fn ModeSpec::to_json(self : ModeSpec) -> Json {
  let o : Map[String, Json] = { "name": Json::string(self.name) }
  for k, v in self.options {
    o[k] = v
  }
  Json::object(o)
}

///|
/// A mode: a factory for parse states plus static properties.
pub(all) struct Mode {
  mut name : String
  /// Create a start state. The argument is the base indentation.
  start_state : (Int32) -> &ModeState
  /// Whether this mode has a meaningful start state. Modes without one are
  /// treated as stateless by the highlighter.
  has_state : Bool
  /// Whether this mode nests inner modes (affects highlight restarts).
  has_inner_mode : Bool
  /// Whether the mode can compute indentation.
  has_indent : Bool
  mut electric_chars : String?
  mut electric_input : @js.RegExp?
  mut line_comment : String?
  mut block_comment_start : String?
  mut block_comment_end : String?
  mut block_comment_lead : String?
  mut block_comment_continue : String?
  mut flatten_spans : Bool?
  mut helper_type : String?
  /// Additional properties (`fold`, `closeBrackets`, `lineSeparator`, ...).
  props : Map[String, Json]
  /// Mode-specific functions that addons may call, e.g. `xmlCurrentTag`.
  funcs : Map[String, (&ModeState) -> Json]
  /// Mode-specific functions that also take a stream, e.g.
  /// `expressionAllowed`.
  stream_funcs : Map[String, (StringStream, &ModeState) -> Json]
}

///|
pub fn Mode::new(
  name : String,
  start_state : (Int32) -> &ModeState,
  has_state~ : Bool = true,
  has_inner_mode~ : Bool = false,
  has_indent~ : Bool = false,
  electric_chars? : String,
  electric_input? : @js.RegExp,
  line_comment? : String,
  block_comment_start? : String,
  block_comment_end? : String,
  block_comment_lead? : String,
  block_comment_continue? : String,
  flatten_spans? : Bool,
  helper_type? : String,
  props~ : Map[String, Json] = Map([]),
) -> Mode {
  {
    name,
    start_state,
    has_state,
    has_inner_mode,
    has_indent,
    electric_chars,
    electric_input,
    line_comment,
    block_comment_start,
    block_comment_end,
    block_comment_lead,
    block_comment_continue,
    flatten_spans,
    helper_type,
    props,
    funcs: Map([]),
    stream_funcs: Map([]),
  }
}

///|
pub fn Mode::get_prop(self : Mode, key : String) -> Json? {
  self.props.get(key)
}

///|
/// A simple stateless state wrapping a token function.
priv struct FnState {
  tok : (StringStream) -> String?
}

///|
impl ModeState for FnState with fn copy(self) {
  self
}

///|
impl ModeState for FnState with fn token(self, stream) {
  (self.tok)(stream)
}

///|
/// Build a stateless mode (like overlays) from a token function.
pub fn Mode::stateless(
  name : String,
  token : (StringStream) -> String?,
) -> Mode {
  let st : &ModeState = { tok: token, }
  Mode::new(name, _ => st, has_state=false)
}

///|
/// Copy a state.
pub fn copy_state(state : &ModeState) -> &ModeState {
  state.copy()
}

///|
/// Given a mode and a state, find the innermost mode and state.
pub fn inner_mode(mode : Mode, state : &ModeState) -> (Mode, &ModeState) {
  let mut mode = mode
  let mut state = state
  while mode.has_inner_mode {
    match state.inner_mode() {
      Some((m, s)) => {
        if physical_equal(m, mode) {
          break
        }
        mode = m
        state = s
      }
      None => break
    }
  }
  (mode, state)
}

///|
pub fn start_state(mode : Mode, base~ : Int32 = 0) -> &ModeState {
  (mode.start_state)(base)
}

// ---- Registry -----------------------------------------------------------

///|
pub type ModeFactory = (ModeConfig, ModeSpec) -> Mode

///|
let modes : Map[String, ModeFactory] = Map([])

///|
let mime_modes : Map[String, ModeSpec] = Map([])

///|
let mode_extensions : Map[String, Map[String, Json]] = Map([])

///|
pub fn define_mode(name : String, factory : ModeFactory) -> Unit {
  modes[name] = factory
}

///|
pub fn define_mime(mime : String, spec : ModeSpec) -> Unit {
  mime_modes[mime] = spec
}

///|
pub fn has_mode(name : String) -> Bool {
  modes.contains(name)
}

///|
pub fn mode_names() -> Array[String] {
  modes.keys().collect()
}

///|
pub fn mime_names() -> Array[String] {
  mime_modes.keys().collect()
}

///|
pub fn mime_spec(mime : String) -> ModeSpec? {
  mime_modes.get(mime)
}

///|
let xml_mime_re : @js.RegExp = @js.RegExp::new("^[\\w\\-]+\\/[\\w\\-]+\\+xml$")

///|
let json_mime_re : @js.RegExp = @js.RegExp::new(
  "^[\\w\\-]+\\/[\\w\\-]+\\+json$",
)

///|
/// Given a MIME type or a spec, return a resolved mode spec.
pub fn resolve_mode(spec : ModeSpec) -> ModeSpec {
  match mime_modes.get(spec.name) {
    Some(found) => {
      if spec.options.is_empty() {
        return { name: found.name, options: found.options.copy(), }
      }
      let options = found.options.copy()
      for k, v in spec.options {
        options[k] = v
      }
      { name: found.name, options, }
    }
    None =>
      if spec.options.is_empty() && xml_mime_re.matches(spec.name) {
        resolve_mode(ModeSpec::new("application/xml"))
      } else if spec.options.is_empty() && json_mime_re.matches(spec.name) {
        resolve_mode(ModeSpec::new("application/json"))
      } else {
        spec
      }
  }
}

///|
/// Find and initialize a mode.
pub fn get_mode(config : ModeConfig, spec : ModeSpec) -> Mode {
  let spec = resolve_mode(spec)
  match modes.get(spec.name) {
    None =>
      if spec.name == "text/plain" || spec.name == "null" {
        null_mode()
      } else {
        get_mode(config, ModeSpec::new("text/plain"))
      }
    Some(factory) => {
      let mode = factory(config, spec)
      match mode_extensions.get(spec.name) {
        Some(exts) =>
          for k, v in exts {
            apply_mode_prop(mode, k, v)
          }
        None => ()
      }
      mode.name = spec.name
      if spec.get_string("helperType") is Some(h) {
        mode.helper_type = Some(h)
      }
      if spec.get("modeProps") is Some(Object(props)) {
        for k, v in props {
          apply_mode_prop(mode, k, v)
        }
      }
      mode
    }
  }
}

///|
fn apply_mode_prop(mode : Mode, k : String, v : Json) -> Unit {
  let s = match v {
    String(s) => Some(s)
    _ => None
  }
  match k {
    "electricChars" => mode.electric_chars = s
    "lineComment" => mode.line_comment = s
    "blockCommentStart" => mode.block_comment_start = s
    "blockCommentEnd" => mode.block_comment_end = s
    "blockCommentLead" => mode.block_comment_lead = s
    "blockCommentContinue" => mode.block_comment_continue = s
    "helperType" => mode.helper_type = s
    "flattenSpans" => mode.flatten_spans = Some(v is True)
    _ => mode.props[k] = v
  }
}

///|
/// Attach properties to a mode from outside its definition.
pub fn extend_mode(mode : String, props : Map[String, Json]) -> Unit {
  let exts = match mode_extensions.get(mode) {
    Some(e) => e
    None => {
      let e = Map([])
      mode_extensions[mode] = e
      e
    }
  }
  for k, v in props {
    exts[k] = v
  }
}

// ---- The null mode -------------------------------------------------------

///|
pub fn null_mode() -> Mode {
  Mode::stateless("null", stream => {
    stream.skip_to_end()
    None
  })
}

///|
fn init {
  define_mode("null", (_, _) => null_mode())
  define_mime("text/plain", ModeSpec::new("null"))
}

// ---- Helpers ----------------------------------------------------------------

///|
let named_helpers : Map[String, Map[String, @js.JsVal]] = Map([])

///|
/// Register a helper value (e.g. a `wordChars` regexp or a fold function)
/// under a type and name.
pub fn register_helper(ty : String, name : String, value : @js.JsVal) -> Unit {
  match named_helpers.get(ty) {
    Some(m) => m[name] = value
    None => named_helpers[ty] = Map::from_array([(name, value)])
  }
}

///|
pub fn get_named_helper(ty : String, name : String) -> @js.JsVal? {
  match named_helpers.get(ty) {
    Some(m) => m.get(name)
    None => None
  }
}

///|
pub fn has_helper_type(ty : String) -> Bool {
  named_helpers.contains(ty)
}

// ---- Mode lookup by name ------------------------------------------------------

///|
let mode_name_resolver : Ref[((String) -> String?)?] = { val: None, }

///|
/// Install a function mapping a language name (e.g. "js", "C++") to a MIME
/// type or mode name, as `CodeMirror.findModeByName` (mode/meta.js) does.
pub fn set_mode_name_resolver(f : (String) -> String?) -> Unit {
  mode_name_resolver.val = Some(f)
}

///|
/// Resolve a language name to a mode spec name, if a resolver is installed.
pub fn find_mode_by_name(name : String) -> String? {
  match mode_name_resolver.val {
    Some(f) => f(name)
    None => None
  }
}
