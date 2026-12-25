// The mode interface and mode registry.

///|
/// The parse state of a mode. A mode's tokenizer, indenter and other
/// state-dependent operations are methods on its state type.
pub(open) trait ModeState {
  /// Produce an independent copy of the state.
  fn copy(Self) -> &ModeState
  /// Read one token from the stream, advancing it, and return its style.
  fn token(Self, StringStream) -> String?
  /// Called for blank lines. Returns an optional line style.
  fn blank_line(Self) -> String? = _
  /// Called for a blank line with its stream (no text, but its tab size and
  /// lookahead). `Unhandled`, the default, means the state has no handler
  /// of this kind: callers fall back to `blank_line`. A wrapper that handles
  /// blank lines says so here, so its inner mode is not called again.
  fn blank_line_in(Self, StringStream) -> BlankLine = _
  /// Compute indentation for a line starting with `text_after`.
  /// `None` means the mode cannot determine indentation (CodeMirror.Pass).
  fn indent(Self, String, String) -> Int32? = _
  /// The indentation of a line starting with `text_after` (its whole text
  /// is `line`), measured with tabs every `tab_size` columns, as a richer
  /// answer than `indent`. `None`, the default, means the mode does not
  /// answer this way: the editor asks `indent`.
  fn indent_decision(Self, String, String, Int32) -> IndentDecision? = _
  /// For modes that nest other modes: the innermost mode and state.
  fn inner_mode(Self) -> (Mode, &ModeState)? = _
  /// Inspect a named field of the state, for addons that need it.
  fn get(Self, String) -> Json = _
  /// Update a named field of the state (for foreign code that writes state).
  fn set(Self, String, Json) -> Unit = _
  /// Read a field holding a foreign value (such as a tokenizer function
  /// installed by a JavaScript hook). `None` falls back to `get`.
  fn get_foreign(Self, String) -> Foreign? = _
  /// Store a foreign value in a field. Returns false to fall back to `set`.
  fn set_foreign(Self, String, Foreign) -> Bool = _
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
impl ModeState with fn blank_line_in(_, _) {
  Unhandled
}

///|
/// What `ModeState::blank_line_in` did with a blank line.
#derive(Eq, Debug)
pub(all) enum BlankLine {
  /// The state has no such handler.
  Unhandled
  /// The state handled the line, with this line style.
  Handled(String?)
}

///|
/// Run `state`'s blank-line handler once: `blank_line_in` if it has one,
/// else `blank_line`.
pub fn blank_line_of(state : &ModeState, stream : StringStream) -> String? {
  match state.blank_line_in(stream) {
    Handled(style) => style
    Unhandled => state.blank_line()
  }
}

///|
/// Handle a blank line as the highlighter does (CodeMirror's
/// `callBlankLine`): the state's own handler, or, when it has none of the
/// stream kind and `blank_line` gives no style, the innermost mode's.
pub fn call_blank_line(
  mode : Mode,
  state : &ModeState,
  stream : StringStream,
) -> String? {
  match state.blank_line_in(stream) {
    Handled(style) => style
    Unhandled =>
      match state.blank_line() {
        Some(style) => Some(style)
        None if mode.has_inner_mode => {
          let (_, inner) = inner_mode(mode, state)
          if physical_equal(inner, state) {
            None
          } else {
            blank_line_of(inner, stream)
          }
        }
        None => None
      }
  }
}

///|
impl ModeState with fn indent(_, _, _) {
  None
}

///|
impl ModeState with fn indent_decision(_, _, _, _) {
  None
}

///|
/// What a mode says a line's indentation should be: see
/// `ModeState::indent_decision`.
#derive(Eq, Debug)
pub(all) enum IndentDecision {
  /// This visual column (at most 150 is used; a negative one is 0).
  Column(Int32)
  /// No opinion: the previous line's indentation.
  Default
  /// Leave the line's whitespace as it is, even when it is only whitespace
  /// and even on Enter.
  Keep
  /// CodeMirror's `Pass`: keep an ordinary line, clear a whitespace-only
  /// one, and on Enter use the previous line's indentation.
  Pass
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
/// A value owned by the host language, such as a JavaScript function that a
/// hook stores in a mode state. The mode package only passes it through.
#external
pub type Foreign

///|
/// Configuration passed to mode factories (a subset of the editor options).
pub(all) struct ModeConfig {
  indent_unit : Int32
  tab_size : Int32
  /// Any other editor options, by name.
  extra : Map[String, Json]
}

///|
#alias(new, pending_deprecated="Use `ModeConfig(...)` instead")
pub fn ModeConfig::ModeConfig(
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 4,
  extra~ : Map[String, Json] = Map([]),
) -> ModeConfig {
  { indent_unit, tab_size, extra, }
}

///|
/// A mode specification: a name plus options.
pub(all) struct ModeSpec {
  name : String
  options : Map[String, Json]
}

///|
#alias(new, pending_deprecated="Use `ModeSpec(...)` instead")
pub fn ModeSpec::ModeSpec(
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
  /// Whether smart indentation must read the exact state before a line
  /// (`exact_state_before`) rather than the highlighter's, which may be
  /// guessed or stale.
  exact_indent : Bool
  /// Whether `ModeState::copy` gives a state that shares nothing mutable
  /// with the original, inner modes' states included, so that a saved copy
  /// cannot change. CodeMirror's modes may copy shallowly (Go shares its
  /// contexts); the exact query caches states only for modes that say so.
  independent_copies : Bool
  mut electric_chars : String?
  mut electric_input : ElectricInput?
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
#alias(new, pending_deprecated="Use `Mode(...)` instead")
pub fn Mode::Mode(
  name : String,
  start_state : (Int32) -> &ModeState,
  has_state~ : Bool = true,
  has_inner_mode~ : Bool = false,
  has_indent~ : Bool = false,
  exact_indent~ : Bool = false,
  independent_copies~ : Bool = false,
  electric_chars? : String,
  electric_input? : ElectricInput,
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
    exact_indent,
    independent_copies,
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
      if spec.options.is_empty() && is_xml_mime(spec.name) {
        resolve_mode(ModeSpec::new("application/xml"))
      } else if spec.options.is_empty() && is_json_mime(spec.name) {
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
