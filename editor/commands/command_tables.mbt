// Named commands and key maps for one host type. The browser editor has one
// pair of tables (in core); a native host keeps its own, filled with the same
// built-in commands and key maps.

///|
pub struct CommandTable[H] {
  commands : Map[String, Command[H]]
  /// Consulted before `commands` by `find` (the JavaScript API installs one,
  /// so that commands defined from JavaScript take effect).
  mut resolver : ((String) -> Command[H]?)?
}

///|
#alias(new, pending_deprecated="Use `CommandTable(...)` instead")
pub fn[H] CommandTable::CommandTable() -> CommandTable[H] {
  { commands: Map([]), resolver: None, }
}

///|
/// Define (or override) a named command.
pub fn[H] CommandTable::set(
  self : CommandTable[H],
  name : String,
  f : Command[H],
) -> Unit {
  self.commands[name] = f
}

///|
/// The command defined under `name` in the table itself.
pub fn[H] CommandTable::get(
  self : CommandTable[H],
  name : String,
) -> Command[H]? {
  self.commands.get(name)
}

///|
/// The command `name` resolves to: the resolver's, if it has one, otherwise
/// the table's.
pub fn[H] CommandTable::find(
  self : CommandTable[H],
  name : String,
) -> Command[H]? {
  match self.resolver {
    Some(r) =>
      match r(name) {
        Some(c) => return Some(c)
        None => ()
      }
    None => ()
  }
  self.commands.get(name)
}

///|
pub fn[H] CommandTable::names(self : CommandTable[H]) -> Array[String] {
  self.commands.keys().collect()
}

///|
pub fn[H] CommandTable::set_resolver(
  self : CommandTable[H],
  f : (String) -> Command[H]?,
) -> Unit {
  self.resolver = Some(f)
}

///|
pub struct KeyMapTable[H] {
  maps : Map[String, KeyMap[H]]
  /// Consulted before `maps` by `get` (the JavaScript API installs one).
  mut resolver : ((String) -> KeyMap[H]?)?
}

///|
#alias(new, pending_deprecated="Use `KeyMapTable(...)` instead")
pub fn[H] KeyMapTable::KeyMapTable() -> KeyMapTable[H] {
  { maps: Map([]), resolver: None, }
}

///|
/// Define a named key map; the map takes the name.
pub fn[H] KeyMapTable::set(
  self : KeyMapTable[H],
  name : String,
  map : KeyMap[H],
) -> Unit {
  map.name = Some(name)
  self.maps[name] = map
}

///|
/// The key map `name` resolves to: the resolver's, if it has one, otherwise
/// the table's.
pub fn[H] KeyMapTable::get(self : KeyMapTable[H], name : String) -> KeyMap[H]? {
  match self.resolver {
    Some(r) =>
      match r(name) {
        Some(m) => return Some(m)
        None => ()
      }
    None => ()
  }
  self.maps.get(name)
}

///|
/// Names of the key maps defined in the table itself.
pub fn[H] KeyMapTable::names(self : KeyMapTable[H]) -> Array[String] {
  self.maps.keys().collect()
}

///|
pub fn[H] KeyMapTable::set_resolver(
  self : KeyMapTable[H],
  f : (String) -> KeyMap[H]?,
) -> Unit {
  self.resolver = Some(f)
}

///|
/// The key map a reference stands for, resolving names live.
pub fn[H] KeyMapTable::resolve(
  self : KeyMapTable[H],
  r : KeyMapRef[H],
) -> KeyMap[H]? {
  match r {
    Named(n) => self.get(n)
    Inline(m) => Some(m)
  }
}
