// Access to JavaScript values from native modes, for modes that are extended
// by JavaScript code (for example the clike mode's hooks, used by PHP and
// Dart). The JavaScript API installs the bridge.

///|
pub(all) struct ForeignBridge {
  /// Resolve a mode spec value that stands for a JavaScript value
  /// (`{"$jsref": n}`).
  deref : (Json) -> @js.JsVal?
  /// Call a JavaScript function as `f(stream, state, ...args)`, keeping the
  /// stream positions in sync.
  call : (@js.JsVal, StringStream, &ModeState, Array[@js.JsVal]) -> @js.JsVal
}

///|
let foreign_bridge : Ref[ForeignBridge?] = { val: None, }

///|
pub fn set_foreign_bridge(b : ForeignBridge) -> Unit {
  foreign_bridge.val = Some(b)
}

///|
/// The JavaScript value a spec option stands for, if any.
pub fn foreign_value(j : Json) -> @js.JsVal? {
  match foreign_bridge.val {
    Some(b) => (b.deref)(j)
    None => None
  }
}

///|
/// Call a JavaScript function on a stream and state.
pub fn call_foreign(
  f : @js.JsVal,
  stream : StringStream,
  state : &ModeState,
  args : Array[@js.JsVal],
) -> @js.JsVal {
  match foreign_bridge.val {
    Some(b) => (b.call)(f, stream, state, args)
    None => @js.JsVal::undefined()
  }
}
