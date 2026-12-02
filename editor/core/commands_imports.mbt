// Names from the command layer that core uses unqualified. A private
// `using`, so core's interface still names `@commands`.

///|
using @commands {
  trait CommandHost,
  trait LineLayout,
  type Command,
  type CommandTable,
  type Coords,
  type KeyBinding,
  type KeyDispatchResult,
  type KeyMap,
  type KeyMapTable,
  type LookupResult,
  dispatch_key_name,
  handle_char_name,
  handle_key_name,
  install_builtin_commands,
  lookup_key_stack,
  resolve_binding,
}
