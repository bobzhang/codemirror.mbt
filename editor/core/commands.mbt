// Commands are parameter-less actions that can be performed on an editor,
// mostly used for keybindings.

///|
/// The browser editor's named commands.
let commands : CommandTable[Editor] = CommandTable::new()

///|
/// Install a function consulted before the built-in command table (used by
/// the JavaScript API so that commands defined from JS take effect).
pub fn set_command_resolver(f : (String) -> Command[Editor]?) -> Unit {
  commands.set_resolver(f)
}

///|
fn find_command(name : String) -> Command[Editor]? {
  commands.find(name)
}

///|
/// Define (or override) a named command.
pub fn define_command(name : String, f : Command[Editor]) -> Unit {
  commands.set(name, f)
}

///|
pub fn get_command(name : String) -> Command[Editor]? {
  commands.get(name)
}

///|
pub fn command_names() -> Array[String] {
  commands.names()
}
