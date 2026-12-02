// Key maps, tables and lookup for a host other than the browser editor.

///|
/// A host other than the browser editor.
priv struct OtherHost {
  name : String
}

///|
test "key maps, tables and their callbacks work for any host type" {
  let table : @commands.KeyMapTable[OtherHost] = @commands.KeyMapTable::new()
  let map : @commands.KeyMap[OtherHost] = @commands.KeyMap::new({
    "Ctrl-X Ctrl-S": @commands.Cmd("save"),
  })
  let seen = []
  map.set_call((key, host) => {
    seen.push(host.name + ":" + key)
    None
  })
  map.set_dyn_fallthrough(() => [@commands.Named("other")])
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
  let normalized = @commands.normalize_key_map(map)
  assert_true(normalized.bindings().get("Ctrl-X") is Some(@commands.Multi))
  assert_true(
    normalized.bindings().get("Ctrl-X Ctrl-S") is Some(@commands.Cmd(_)),
  )
  table.set("mine", normalized)
  assert_eq(normalized.name(), Some("mine"))
  let parsed : @commands.KeyMap[OtherHost] = @commands.KeyMap::from_json({
    "Ctrl-A": "selectAll",
    "fallthrough": "mine",
  }).unwrap()
  table.set("parsed", parsed)
  assert_eq(table.names().length(), 2)
  assert_true(table.resolve(@commands.Named("parsed")) is Some(_))
  assert_eq(parsed.fallthrough().length(), 1)
}

///|
test "key lookup works for any host type, with its four outcomes" {
  let table : @commands.KeyMapTable[OtherHost] = @commands.KeyMapTable::new()
  table.set(
    "base",
    @commands.KeyMap::new({
      "Ctrl-B": @commands.Cmd("bold"),
      "Ctrl-D": @commands.Disabled,
    }),
  )
  let top = @commands.normalize_key_map(
    @commands.KeyMap::new({ "Ctrl-K Ctrl-C": @commands.Cmd("comment") }, fallthrough=[
      @commands.Named("base"),
    ]),
  )
  let host = { name: "h", }
  let ran = []
  let handle = (b : @commands.KeyBinding[OtherHost]) => {
    match b {
      @commands.Cmd(name) => {
        ran.push(name)
        name != "declined"
      }
      _ => false
    }
  }
  let look = (key : String) => {
    @commands.lookup_key(table, key, @commands.Inline(top), handle, host)
  }
  assert_true(look("Ctrl-B") is Some(@commands.Handled))
  assert_true(look("Ctrl-D") is Some(@commands.Nothing))
  assert_true(look("Ctrl-K") is Some(@commands.MultiKey))
  assert_true(look("Ctrl-K Ctrl-C") is Some(@commands.Handled))
  assert_true(look("Ctrl-Z") is None)
  assert_eq(ran, ["bold", "comment"])
  // A binding the handler declines falls through to the next map.
  top.bindings().set("Ctrl-B", @commands.Cmd("declined"))
  ran.clear()
  assert_true(look("Ctrl-B") is Some(@commands.Handled))
  assert_eq(ran, ["declined", "bold"])
  // When every binding is declined, there is no result.
  table.set(
    "base",
    @commands.KeyMap::new({ "Ctrl-B": @commands.Cmd("declined") }),
  )
  ran.clear()
  assert_true(look("Ctrl-B") is None)
  assert_eq(ran, ["declined", "declined"])
}

///|
test "motion commands are the go… names" {
  assert_true(@commands.is_motion_command("goLineUp"))
  assert_true(@commands.is_motion_command("goDocEnd"))
  assert_false(@commands.is_motion_command("go"))
  assert_false(@commands.is_motion_command("golf"))
  assert_false(@commands.is_motion_command("goÄ"))
  assert_false(@commands.is_motion_command("delCharBefore"))
}
