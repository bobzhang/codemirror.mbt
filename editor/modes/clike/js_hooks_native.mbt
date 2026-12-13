///|
priv enum ClikeJsHandlers {}

///|
fn ClikeJsHandlers::names(_self : ClikeJsHandlers) -> Array[String] {
  []
}

///|
priv struct ClikeJsState {}

///|
fn ClikeJsState::new(_handlers : ClikeJsHandlers?) -> ClikeJsState {
  ClikeJsState::{ }
}

///|
fn ClikeJsState::copy(self : ClikeJsState) -> ClikeJsState {
  self
}

///|
fn ClikeJsState::has_hook(_self : ClikeJsState) -> Bool {
  false
}

///|
fn ClikeJsState::get_foreign(
  _self : ClikeJsState,
  _state : State,
  _key : String,
) -> @mode.Foreign? {
  None
}

///|
fn ClikeJsState::set_foreign(
  _self : ClikeJsState,
  _state : State,
  _key : String,
  _value : @mode.Foreign,
) -> Bool {
  false
}

///|
fn ClikeJsState::call_hook(
  _self : ClikeJsState,
  _owner : Editor,
  _editor : @mode.StringStream,
  _call : @shared.HookCall,
  start : Int32,
  pos : Int32,
) -> (Int32, Int32, String??) {
  (start, pos, None)
}

///|
fn foreign_words(_j : Json) -> ((String) -> Bool)? {
  None
}

///|
fn spec_unit_rule(
  _spec : @mode.ModeSpec,
  _key : String,
) -> ((String, Int32) -> Bool)? {
  None
}

///|
fn spec_number_rule(
  _spec : @mode.ModeSpec,
  _key : String,
) -> ((String, Int32) -> Int32?)? {
  None
}

///|
fn spec_reserved_identifier(
  _spec : @mode.ModeSpec,
  _key : String,
) -> ((String) -> Bool)? {
  None
}

///|
fn spec_dont_indent_statements(
  _spec : @mode.ModeSpec,
  _key : String,
) -> ((String) -> Bool)? {
  None
}

///|
fn parse_js_hooks(_spec : @mode.ModeSpec) -> ClikeJsHandlers? {
  None
}

///|
fn register_hint_words(_helper_type : String, _words : Array[String]) -> Unit {
  ()
}

///|
fn register_php_word_chars() -> Unit {
  ()
}
