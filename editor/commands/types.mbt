// The types of commands and key maps, generic over the host `H` that runs
// them.

///|
/// Raised (or returned) by commands and handlers to signal that they do not
/// handle a given situation (CodeMirror.Pass).
pub(all) suberror Pass

///|
/// A command run on a host of type `H` (the browser `Editor`, or a native
/// host): an action without parameters, mostly bound to keys.
pub type Command[H] = (H) -> Unit raise

///|
pub(all) enum KeyBinding[H] {
  Cmd(String)
  Fn(Command[H])
  Disabled
  Multi
}

///|
pub(all) enum KeyMapRef[H] {
  Named(String)
  Inline(KeyMap[H])
}

///|
pub struct KeyMap[H] {
  bindings : Map[String, KeyBinding[H]]
  fallthrough : Array[KeyMapRef[H]]
  mut dyn_fallthrough : (() -> Array[KeyMapRef[H]])?
  mut attach : ((H, KeyMap[H]?) -> Unit)?
  mut detach : ((H, KeyMap[H]?) -> Unit)?
  mut call : ((String, H) -> KeyBinding[H]?)?
  mut name : String?
}

///|
/// Build a keymap from a JSON object of key -> command name (or false).
pub fn[H] KeyMap::from_json(j : Json) -> KeyMap[H]? {
  guard j is Object(o) else { return None }
  let b = Map([])
  let fall = []
  for k, v in o {
    if k == "fallthrough" {
      match v {
        String(s) => fall.push(Named(s))
        Array(a) =>
          for x in a {
            if x is String(s) {
              fall.push(Named(s))
            }
          }
        _ => ()
      }
      continue
    }
    match v {
      String(s) => b[k] = Cmd(s)
      False => b[k] = Disabled
      _ => ()
    }
  }
  Some(normalize_key_map(KeyMap::new(b, fallthrough=fall)))
}

///|
pub fn[H] KeyMap::bindings(self : KeyMap[H]) -> Map[String, KeyBinding[H]] {
  self.bindings
}

///|
pub fn[H] KeyMap::fallthrough(self : KeyMap[H]) -> Array[KeyMapRef[H]] {
  self.fallthrough
}

///|
pub fn[H] KeyMap::set_call(
  self : KeyMap[H],
  f : (String, H) -> KeyBinding[H]?,
) -> Unit {
  self.call = Some(f)
}

///|
pub fn[H] KeyMap::set_dyn_fallthrough(
  self : KeyMap[H],
  f : () -> Array[KeyMapRef[H]],
) -> Unit {
  self.dyn_fallthrough = Some(f)
}

///|
pub fn[H] KeyMap::set_attach(
  self : KeyMap[H],
  f : (H, KeyMap[H]?) -> Unit,
) -> Unit {
  self.attach = Some(f)
}

///|
pub fn[H] KeyMap::set_detach(
  self : KeyMap[H],
  f : (H, KeyMap[H]?) -> Unit,
) -> Unit {
  self.detach = Some(f)
}

///|
pub fn[H] KeyMap::name(self : KeyMap[H]) -> String? {
  self.name
}
