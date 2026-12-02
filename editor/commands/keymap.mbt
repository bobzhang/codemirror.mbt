// Key maps: building them, naming keys, looking keys up, and the default
// maps.

///|
pub fn[H] KeyMap::new(
  bindings : Map[String, KeyBinding[H]],
  fallthrough~ : Array[KeyMapRef[H]] = [],
  name? : String,
) -> KeyMap[H] {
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
pub fn[H] KeyMap::of_commands(
  pairs : Array[(String, String)],
  fallthrough~ : Array[String] = [],
) -> KeyMap[H] {
  let b = Map([])
  for p in pairs {
    b[p.0] = Cmd(p.1)
  }
  KeyMap::new(b, fallthrough=fallthrough.map(n => Named(n)))
}

///|
/// Install the default key maps into `table`: "basic", "pcDefault",
/// "macDefault", "emacsy", and "default" (the platform's: `mac` picks
/// "macDefault").
pub fn[H] install_default_key_maps(table : KeyMapTable[H], mac~ : Bool) -> Unit {
  table.set(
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
  table.set(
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
  table.set(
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
  table.set(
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
  let default = if mac {
    table.maps["macDefault"]
  } else {
    table.maps["pcDefault"]
  }
  table.maps["default"] = default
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
/// Whether a modifier is one of `names`, ignoring ASCII case (the regexps
/// upstream uses also fold a few non-ASCII letters, which do not occur in key
/// names).
fn modifier_is(m : String, names : Array[String]) -> Bool {
  names.iter().any(n => m.equal_ignore_ascii_case(n))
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
pub fn[H] normalize_key_map(keymap : KeyMap[H]) -> KeyMap[H] {
  let copy : Map[String, KeyBinding[H]] = Map([])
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
/// What looking a key up found. `None` (no result) means that no map handled
/// the key, disabled it or claimed it as a sequence prefix: either nothing is
/// bound, or the handler declined every binding found. Lookup can continue
/// with the next map, but cannot conclude that the key is unbound.
pub(all) enum LookupResult {
  /// A disabled binding: lookup stops, and the host's default action runs.
  Nothing
  /// The first key of a sequence: the host waits for the next key.
  MultiKey
  /// A binding handled the key.
  Handled
}

///|
/// Look a key up in a key map and its fallthrough maps (names resolved in
/// `table` on each visit), offering each binding found to `handle`, which
/// returns whether it handled the key.
pub fn[H] lookup_key(
  table : KeyMapTable[H],
  key : String,
  map : KeyMapRef[H],
  handle : (KeyBinding[H]) -> Bool,
  host : H,
) -> LookupResult? {
  guard table.resolve(map) is Some(map) else { return None }
  let found = match map.call {
    Some(c) => c(key, host)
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
    match lookup_key(table, key, f, handle, host) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  None
}

///|
/// Whether a command is a cursor motion (its name starts with "go" and an
/// ASCII capital), which Shift turns into selection extension when no
/// `Shift-` binding handles the key.
pub fn is_motion_command(name : String) -> Bool {
  name.length() >= 3 &&
  name.code_unit_at(0) == 'g' &&
  name.code_unit_at(1) == 'o' &&
  name.code_unit_at(2) >= 'A' &&
  name.code_unit_at(2) <= 'Z'
}

///|
/// Modifier key presses don't count as 'real' key presses for the purpose
/// of keymap fallthrough.
fn is_modifier_key_name(name : String) -> Bool {
  name == "Ctrl" || name == "Alt" || name == "Shift" || name == "Mod"
}
