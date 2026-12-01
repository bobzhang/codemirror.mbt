// Named helpers (CodeMirror.registerHelper): JavaScript values registered
// by type and name.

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
