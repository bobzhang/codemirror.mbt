// KEYMAPS

///|
pub fn KeyMap::new(
  bindings : Map[String, KeyBinding],
  fallthrough~ : Array[KeyMapRef] = [],
  name? : String,
) -> KeyMap {
  {
    bindings,
    fallthrough,
    dyn_fallthrough: None,
    attach: None,
    detach: None,
    call: None,
    name,
  }
}

///|
/// Build a keymap from (key, command-name) pairs.
pub fn KeyMap::of_commands(
  pairs : Array[(String, String)],
  fallthrough~ : Array[String] = [],
) -> KeyMap {
  let b = Map([])
  for p in pairs {
    b[p.0] = Cmd(p.1)
  }
  KeyMap::new(b, fallthrough=fallthrough.map(n => Named(n)))
}

///|
let key_maps : Map[String, KeyMap] = Map([])

///|
pub fn define_key_map(name : String, map : KeyMap) -> Unit {
  map.name = Some(name)
  key_maps[name] = map
}

///|
pub fn get_key_map_by_name(name : String) -> KeyMap? {
  match keymap_resolver.val {
    Some(r) =>
      match r(name) {
        Some(m) => return Some(m)
        None => ()
      }
    None => ()
  }
  key_maps.get(name)
}

///|
/// Names of the keymaps defined from MoonBit.
pub fn key_map_names() -> Array[String] {
  key_maps.keys().collect()
}

///|
let keymap_resolver : Ref[((String) -> KeyMap?)?] = { val: None, }

///|
/// Install a function consulted before the named keymap registry.
pub fn set_keymap_resolver(f : (String) -> KeyMap?) -> Unit {
  keymap_resolver.val = Some(f)
}

///|
fn get_key_map(r : KeyMapRef) -> KeyMap? {
  match r {
    Named(n) => get_key_map_by_name(n)
    Inline(m) => Some(m)
  }
}

///|
fn init_default_keymaps() -> Unit {
  define_key_map(
    "basic",
    KeyMap::of_commands([
      ("Left", "goCharLeft"),
      ("Right", "goCharRight"),
      ("Up", "goLineUp"),
      ("Down", "goLineDown"),
      ("End", "goLineEnd"),
      ("Home", "goLineStartSmart"),
      ("PageUp", "goPageUp"),
      ("PageDown", "goPageDown"),
      ("Delete", "delCharAfter"),
      ("Backspace", "delCharBefore"),
      ("Shift-Backspace", "delCharBefore"),
      ("Tab", "defaultTab"),
      ("Shift-Tab", "indentAuto"),
      ("Enter", "newlineAndIndent"),
      ("Insert", "toggleOverwrite"),
      ("Esc", "singleSelection"),
    ]),
  )
  // Note that the save and find-related commands aren't defined by
  // default. User code or addons can define them. Unknown commands are
  // simply ignored.
  define_key_map(
    "pcDefault",
    KeyMap::of_commands(
      [
        ("Ctrl-A", "selectAll"),
        ("Ctrl-D", "deleteLine"),
        ("Ctrl-Z", "undo"),
        ("Shift-Ctrl-Z", "redo"),
        ("Ctrl-Y", "redo"),
        ("Ctrl-Home", "goDocStart"),
        ("Ctrl-End", "goDocEnd"),
        ("Ctrl-Up", "goLineUp"),
        ("Ctrl-Down", "goLineDown"),
        ("Ctrl-Left", "goGroupLeft"),
        ("Ctrl-Right", "goGroupRight"),
        ("Alt-Left", "goLineStart"),
        ("Alt-Right", "goLineEnd"),
        ("Ctrl-Backspace", "delGroupBefore"),
        ("Ctrl-Delete", "delGroupAfter"),
        ("Ctrl-S", "save"),
        ("Ctrl-F", "find"),
        ("Ctrl-G", "findNext"),
        ("Shift-Ctrl-G", "findPrev"),
        ("Shift-Ctrl-F", "replace"),
        ("Shift-Ctrl-R", "replaceAll"),
        ("Ctrl-[", "indentLess"),
        ("Ctrl-]", "indentMore"),
        ("Ctrl-U", "undoSelection"),
        ("Shift-Ctrl-U", "redoSelection"),
        ("Alt-U", "redoSelection"),
      ],
      fallthrough=["basic"],
    ),
  )
  // Very basic readline/emacs-style bindings, which are standard on Mac.
  define_key_map(
    "emacsy",
    KeyMap::of_commands([
      ("Ctrl-F", "goCharRight"),
      ("Ctrl-B", "goCharLeft"),
      ("Ctrl-P", "goLineUp"),
      ("Ctrl-N", "goLineDown"),
      ("Ctrl-A", "goLineStart"),
      ("Ctrl-E", "goLineEnd"),
      ("Ctrl-V", "goPageDown"),
      ("Shift-Ctrl-V", "goPageUp"),
      ("Ctrl-D", "delCharAfter"),
      ("Ctrl-H", "delCharBefore"),
      ("Alt-Backspace", "delWordBefore"),
      ("Ctrl-K", "killLine"),
      ("Ctrl-T", "transposeChars"),
      ("Ctrl-O", "openLine"),
    ]),
  )
  define_key_map(
    "macDefault",
    KeyMap::of_commands(
      [
        ("Cmd-A", "selectAll"),
        ("Cmd-D", "deleteLine"),
        ("Cmd-Z", "undo"),
        ("Shift-Cmd-Z", "redo"),
        ("Cmd-Y", "redo"),
        ("Cmd-Home", "goDocStart"),
        ("Cmd-Up", "goDocStart"),
        ("Cmd-End", "goDocEnd"),
        ("Cmd-Down", "goDocEnd"),
        ("Alt-Left", "goGroupLeft"),
        ("Alt-Right", "goGroupRight"),
        ("Cmd-Left", "goLineLeft"),
        ("Cmd-Right", "goLineRight"),
        ("Alt-Backspace", "delGroupBefore"),
        ("Ctrl-Alt-Backspace", "delGroupAfter"),
        ("Alt-Delete", "delGroupAfter"),
        ("Cmd-S", "save"),
        ("Cmd-F", "find"),
        ("Cmd-G", "findNext"),
        ("Shift-Cmd-G", "findPrev"),
        ("Cmd-Alt-F", "replace"),
        ("Shift-Cmd-Alt-F", "replaceAll"),
        ("Cmd-[", "indentLess"),
        ("Cmd-]", "indentMore"),
        ("Cmd-Backspace", "delWrappedLineLeft"),
        ("Cmd-Delete", "delWrappedLineRight"),
        ("Cmd-U", "undoSelection"),
        ("Shift-Cmd-U", "redoSelection"),
        ("Ctrl-Up", "goDocStart"),
        ("Ctrl-Down", "goDocEnd"),
      ],
      fallthrough=["basic", "emacsy"],
    ),
  )
  let default = if mac { key_maps["macDefault"] } else { key_maps["pcDefault"] }
  key_maps["default"] = default
}

///|
/// Split a key name at each `-` except a final one (`Ctrl--` is Ctrl and the
/// minus key), as `/-(?!$)/` does.
fn split_key_name(name : String) -> Array[String] {
  let parts = []
  let mut start = 0
  for i in 0..<name.length() {
    if name.code_unit_at(i) == '-' && i != name.length() - 1 {
      parts.push(name.unsafe_view(start~, end=i).to_owned())
      start = i + 1
    }
  }
  parts.push(name.unsafe_view(start~, end=name.length()).to_owned())
  parts
}

///|
/// A modifier name in lower case (ASCII only; the regexps upstream uses also
/// fold a few non-ASCII letters, which do not occur in key names).
fn modifier_is(m : String, names : Array[String]) -> Bool {
  let lower = StringBuilder()
  for i in 0..<m.length() {
    let c = m.code_unit_at(i)
    lower.write_char(
      (if c >= 'A' && c <= 'Z' { c.to_int() + 32 } else { c.to_int() }).unsafe_to_char(),
    )
  }
  names.contains(lower.to_string())
}

///|
fn normalize_key_name(name : String) -> String {
  let parts = split_key_name(name)
  let mut name = lst(parts)
  let mut alt = false
  let mut ctrl = false
  let mut shift = false
  let mut cmd = false
  for i in 0..<(parts.length() - 1) {
    let m = parts[i]
    if modifier_is(m, ["cmd", "meta", "m"]) {
      cmd = true
    } else if modifier_is(m, ["a", "alt"]) {
      alt = true
    } else if modifier_is(m, ["c", "ctrl", "control"]) {
      ctrl = true
    } else if modifier_is(m, ["s", "shift"]) {
      shift = true
    } else {
      abort("Unrecognized modifier name: " + m)
    }
  }
  if alt {
    name = "Alt-" + name
  }
  if ctrl {
    name = "Ctrl-" + name
  }
  if cmd {
    name = "Cmd-" + name
  }
  if shift {
    name = "Shift-" + name
  }
  name
}

///|
/// Normalize a keymap: modifier names are put in canonical order, and
/// multi-stroke bindings ("Ctrl-X Ctrl-S") are expanded into prefix
/// entries.
pub fn normalize_key_map(keymap : KeyMap) -> KeyMap {
  let copy : Map[String, KeyBinding] = Map([])
  for keyname, value in keymap.bindings {
    let keys = keyname
      .split(" ")
      .map(k => normalize_key_name(k.to_owned()))
      .collect()
    for i in 0..<keys.length() {
      let (name, v) = if i == keys.length() - 1 {
        (keys.join(" "), value)
      } else {
        (keys[0:i + 1].join(" "), Multi)
      }
      match copy.get(name) {
        None => copy[name] = v
        Some(Multi) if v is Multi => ()
        Some(_) => if !(v is Multi) { copy[name] = v }
      }
    }
  }
  keymap.bindings.clear()
  for k, v in copy {
    keymap.bindings[k] = v
  }
  keymap
}

///|
priv enum LookupResult {
  Nothing
  MultiKey
  Handled
}

///|
fn lookup_key(
  key : String,
  map : KeyMapRef,
  handle : (KeyBinding) -> Bool,
  cm : Editor,
) -> LookupResult? {
  guard get_key_map(map) is Some(map) else { return None }
  let found = match map.call {
    Some(c) => c(key, cm)
    None => map.bindings.get(key)
  }
  match found {
    Some(Disabled) => return Some(Nothing)
    Some(Multi) => return Some(MultiKey)
    Some(b) => if handle(b) { return Some(Handled) }
    None => ()
  }
  let fallthrough = match map.dyn_fallthrough {
    Some(f) => f()
    None => map.fallthrough
  }
  for f in fallthrough {
    match lookup_key(key, f, handle, cm) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  None
}

///|
/// Modifier key presses don't count as 'real' key presses for the purpose
/// of keymap fallthrough.
fn is_modifier_key_name(name : String) -> Bool {
  name == "Ctrl" || name == "Alt" || name == "Shift" || name == "Mod"
}

///|
pub fn add_modifier_names(
  name : String,
  event : @js.Event,
  no_shift~ : Bool = false,
) -> String {
  let base = name
  let mut name = name
  if event.alt_key() && base != "Alt" {
    name = "Alt-" + name
  }
  if (if flip_ctrl_cmd { event.meta_key() } else { event.ctrl_key() }) &&
    base != "Ctrl" {
    name = "Ctrl-" + name
  }
  if (if flip_ctrl_cmd { event.ctrl_key() } else { event.meta_key() }) &&
    base != "Mod" {
    name = "Cmd-" + name
  }
  if !no_shift && event.shift_key() && base != "Shift" {
    name = "Shift-" + name
  }
  name
}

///|
let key_names : Map[Int32, String] = {
  let m : Map[Int32, String] = Map::from_array([
    (3, "Pause"),
    (8, "Backspace"),
    (9, "Tab"),
    (13, "Enter"),
    (16, "Shift"),
    (17, "Ctrl"),
    (18, "Alt"),
    (19, "Pause"),
    (20, "CapsLock"),
    (27, "Esc"),
    (32, "Space"),
    (33, "PageUp"),
    (34, "PageDown"),
    (35, "End"),
    (36, "Home"),
    (37, "Left"),
    (38, "Up"),
    (39, "Right"),
    (40, "Down"),
    (44, "PrintScrn"),
    (45, "Insert"),
    (46, "Delete"),
    (59, ";"),
    (61, "="),
    (91, "Mod"),
    (92, "Mod"),
    (93, "Mod"),
    (106, "*"),
    (107, "="),
    (109, "-"),
    (110, "."),
    (111, "/"),
    (145, "ScrollLock"),
    (173, "-"),
    (186, ";"),
    (187, "="),
    (188, ","),
    (189, "-"),
    (190, "."),
    (191, "/"),
    (192, "`"),
    (219, "["),
    (220, "\\"),
    (221, "]"),
    (222, "'"),
    (224, "Mod"),
    (63232, "Up"),
    (63233, "Down"),
    (63234, "Left"),
    (63235, "Right"),
    (63272, "Delete"),
    (63273, "Home"),
    (63275, "End"),
    (63276, "PageUp"),
    (63277, "PageDown"),
    (63302, "Insert"),
  ])
  // Number keys
  for i in 0..<10 {
    m[i + 48] = i.to_string()
    m[i + 96] = i.to_string()
  }
  // Alphabetic keys
  for i in 65..<=90 {
    m[i] = @js.str_from_code(i)
  }
  // Function keys
  for i in 1..<=12 {
    m[i + 111] = "F" + i.to_string()
    m[i + 63235] = "F" + i.to_string()
  }
  m
}

///|
/// The name of the key for a keyCode, if known.
pub fn key_name_of_code(code : Int32) -> String? {
  key_names.get(code)
}

///|
/// Look up the name of a key as indicated by an event object.
pub fn key_name(event : @js.Event, no_shift~ : Bool = false) -> String? {
  guard key_names.get(event.key_code()) is Some(name) else { return None }
  if event.alt_graph_key() {
    return None
  }
  // Ctrl-ScrollLock has keyCode 3, same as Ctrl-Pause, so we'll use
  // event.code when available
  let name = if event.key_code() == 3 && event.code() != "" {
    event.code()
  } else {
    name
  }
  Some(add_modifier_names(name, event, no_shift~))
}
