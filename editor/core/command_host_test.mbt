///|
/// The browser editor is a command host for code outside core (add-ons and
/// the portable command layer).
fn _editor_is_a_command_host(cm : @core.Editor) -> &@commands.CommandHost {
  cm
}

///|
test "the editor converts to a command host" {
  ignore(_editor_is_a_command_host)
}
