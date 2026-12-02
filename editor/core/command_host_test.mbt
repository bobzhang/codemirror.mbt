///|
/// The browser editor is a command host for code outside core (add-ons and
/// the portable command layer).
fn _editor_is_a_command_host(cm : @core.Editor) -> &@core.CommandHost {
  cm
}

///|
test "the editor converts to a command host" {
  ignore(_editor_is_a_command_host)
}

///|
/// A host other than the browser editor.
priv struct OtherHost {
  name : String
}

///|
test "key maps, tables and their callbacks work for any host type" {
  let table : @core.KeyMapTable[OtherHost] = @core.KeyMapTable::new()
  let map : @core.KeyMap[OtherHost] = @core.KeyMap::new({
    "Ctrl-X Ctrl-S": @core.Cmd("save"),
  })
  let seen = []
  map.set_call((key, host) => {
    seen.push(host.name + ":" + key)
    None
  })
  map.set_dyn_fallthrough(() => [@core.Named("other")])
  map.set_attach((host, _) => seen.push("attach " + host.name))
  map.set_detach((host, _) => seen.push("detach " + host.name))
  let host = { name: "h", }
  match map.call {
    Some(call) => assert_true(call("Ctrl-A", host) is None)
    None => fail("call not installed")
  }
  match map.attach {
    Some(attach) => attach(host, None)
    None => fail("attach not installed")
  }
  assert_eq(seen, ["h:Ctrl-A", "attach h"])
  let normalized = @core.normalize_key_map(map)
  assert_true(normalized.bindings().get("Ctrl-X") is Some(@core.Multi))
  assert_true(normalized.bindings().get("Ctrl-X Ctrl-S") is Some(@core.Cmd(_)))
  table.set("mine", normalized)
  assert_eq(normalized.name(), Some("mine"))
  let parsed : @core.KeyMap[OtherHost] = @core.KeyMap::from_json({
    "Ctrl-A": "selectAll",
    "fallthrough": "mine",
  }).unwrap()
  table.set("parsed", parsed)
  assert_eq(table.names().length(), 2)
  assert_true(table.resolve(@core.Named("parsed")) is Some(_))
  assert_eq(parsed.fallthrough().length(), 1)
}
