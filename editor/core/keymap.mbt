// The browser editor's key maps and the names of browser key events.

///|
/// The browser editor's named key maps.
let key_maps : KeyMapTable[Editor] = KeyMapTable::new()

///|
pub fn define_key_map(name : String, map : KeyMap[Editor]) -> Unit {
  key_maps.set(name, map)
}

///|
pub fn get_key_map_by_name(name : String) -> KeyMap[Editor]? {
  key_maps.get(name)
}

///|
/// Names of the keymaps defined from MoonBit.
pub fn key_map_names() -> Array[String] {
  key_maps.names()
}

///|
/// Install a function consulted before the named keymap registry.
pub fn set_keymap_resolver(f : (String) -> KeyMap[Editor]?) -> Unit {
  key_maps.set_resolver(f)
}

///|
fn init_default_keymaps() -> Unit {
  @commands.install_default_key_maps(key_maps, mac~)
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
