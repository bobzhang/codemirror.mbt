///|
priv struct JsHooks {}

///|
fn JsHooks::from_spec(_spec : @mode.ModeSpec) -> JsHooks {
  JsHooks::{ }
}

///|
fn JsHooks::is_empty(_self : JsHooks) -> Bool {
  true
}

///|
fn JsHooks::call(
  _self : JsHooks,
  _key : Int32,
  _start : Int32,
  _pos : Int32,
  _stream : @mode.StringStream,
  _editor : Editor,
) -> @shared.HookResult? {
  None
}

///|
fn foreign_words(_j : Json) -> ((String) -> Bool)? {
  None
}

///|
fn foreign_rule(_j : Json) -> ((String, Int32) -> Bool)? {
  None
}
