///|
/// A host that records the commands it runs, whether Shift was released for
/// them, and the sequence resets it was asked to schedule.
priv struct LogHost {
  log : Array[String]
}

///|
fn describe(r : @commands.KeyDispatchResult) -> String {
  let outcome = match r.outcome {
    Some(Handled) => "handled"
    Some(MultiKey) => "multi"
    Some(Nothing) => "nothing"
    None => "none"
  }
  let flags = (if r.swallowed { " swallowed" } else { "" }) +
    (if r.found() { " found" } else { "" }) +
    (if r.consumed() { " consumed" } else { "" })
  "\{outcome} \{r.matched}\{flags}"
}

///|
/// Tables, a configured map and a dispatcher for `LogHost`, in the shape a
/// native host wires them up.
priv struct Fixture {
  host : LogHost
  commands : @commands.CommandTable[LogHost]
  key_maps : @commands.KeyMapTable[LogHost]
  added : Array[@commands.KeyMap[LogHost]]
  mut extra : @commands.KeyMap[LogHost]?
  pending : Ref[String?]
}

///|
fn Fixture::new() -> Fixture {
  let commands : @commands.CommandTable[LogHost] = @commands.CommandTable::new()
  for
    name in [
      "goCharLeft", "indentLess", "newline", "save", "comment", "extra", "added",
      "quote",
    ] {
    commands.set(name, host => host.log.push(name))
  }
  commands.set("fails", _ => fail("declined"))
  let key_maps : @commands.KeyMapTable[LogHost] = @commands.KeyMapTable::new()
  key_maps.set(
    "base",
    @commands.normalize_key_map(
      @commands.KeyMap::new({
        "Left": @commands.Cmd("goCharLeft"),
        "Shift-Tab": @commands.Cmd("indentLess"),
        "Enter": @commands.Cmd("newline"),
        "Ctrl-X Ctrl-S": @commands.Cmd("save"),
        "Ctrl-X 'q'": @commands.Cmd("quote"),
        "Ctrl-K": @commands.Cmd("fails"),
        "Ctrl-D": @commands.Disabled,
        "'a'": @commands.Cmd("comment"),
        "Ctrl-E": @commands.Cmd("newline"),
      }),
    ),
  )
  {
    host: { log: [], },
    commands,
    key_maps,
    added: [],
    extra: None,
    pending: { val: None, },
  }
}

///|
fn Fixture::lookup(
  self : Fixture,
  name : String,
  handle : (@commands.KeyBinding[LogHost]) -> Bool,
) -> @commands.LookupResult? {
  @commands.lookup_key_stack(
    self.key_maps,
    self.added,
    () => self.extra,
    () => "base",
    name,
    handle,
    self.host,
  )
}

///|
fn Fixture::run(
  self : Fixture,
  b : @commands.KeyBinding[LogHost],
  drop_shift : Bool,
) -> Bool {
  guard @commands.resolve_binding(self.commands, b) is Some(f) else {
    return false
  }
  if drop_shift {
    self.host.log.push("(shift released)")
  }
  f(self.host) catch {
    _ => return false
  }
  true
}

///|
fn Fixture::schedule_reset(self : Fixture, seq : String) -> Unit {
  self.host.log.push("reset " + seq)
}

///|
fn Fixture::key(self : Fixture, name : String, shift~ : Bool = false) -> String {
  describe(
    @commands.handle_key_name(
      self.pending,
      name,
      shift,
      seq => self.schedule_reset(seq),
      (n, h) => self.lookup(n, h),
      (b, d) => self.run(b, d),
    ),
  )
}

///|
fn Fixture::char(self : Fixture, ch : String) -> String {
  describe(
    @commands.handle_char_name(
      self.pending,
      ch,
      seq => self.schedule_reset(seq),
      (n, h) => self.lookup(n, h),
      (b, d) => self.run(b, d),
    ),
  )
}

///|
fn Fixture::take_log(self : Fixture) -> String {
  let s = self.host.log.join(", ")
  self.host.log.clear()
  s
}

///|
test "keys dispatch through the host's maps: added, extra, then configured" {
  let f = Fixture::new()
  inspect(f.key("Ctrl-E"), content="handled Ctrl-E found consumed")
  inspect(f.take_log(), content="newline")
  f.extra = Some(@commands.KeyMap::new({ "Ctrl-E": @commands.Cmd("extra") }))
  inspect(f.key("Ctrl-E"), content="handled Ctrl-E found consumed")
  inspect(f.take_log(), content="extra")
  f.added.push(@commands.KeyMap::new({ "Ctrl-E": @commands.Cmd("added") }))
  inspect(f.key("Ctrl-E"), content="handled Ctrl-E found consumed")
  inspect(f.take_log(), content="added")
  // A disabled key stops the lookup without being consumed; an unbound key
  // and a command that fails are not found.
  inspect(f.key("Ctrl-D"), content="nothing Ctrl-D found")
  inspect(f.key("Ctrl-Q"), content="none Ctrl-Q")
  inspect(f.key("Ctrl-K"), content="none Ctrl-K")
  inspect(f.take_log(), content="")
}

///|
test "lower tiers are read when the lookup reaches them" {
  let f = Fixture::new()
  // An added binding that installs new extra keys and then declines hands
  // the key to the new extra keys.
  f.commands.set("swap", host => {
    host.log.push("swap")
    f.extra = Some(@commands.KeyMap::new({ "Ctrl-E": @commands.Cmd("extra") }))
    fail("declined")
  })
  f.added.push(@commands.KeyMap::new({ "Ctrl-E": @commands.Cmd("swap") }))
  inspect(f.key("Ctrl-E"), content="handled Ctrl-E found consumed")
  inspect(f.take_log(), content="swap, extra")
}

///|
test "multi-key sequences wait for their next key" {
  let f = Fixture::new()
  inspect(f.key("Ctrl-X"), content="multi Ctrl-X found consumed")
  debug_inspect(
    f.pending.val,
    content=(
      #|Some("Ctrl-X")
    ),
  )
  // A modifier on its own is swallowed: found, not consumed, still pending.
  inspect(f.key("Ctrl"), content="none Ctrl swallowed found")
  debug_inspect(
    f.pending.val,
    content=(
      #|Some("Ctrl-X")
    ),
  )
  // The sequence matches. The reset is scheduled before the command runs,
  // and the sequence stays pending until it fires.
  inspect(f.key("Ctrl-S"), content="handled Ctrl-X Ctrl-S found consumed")
  debug_inspect(
    f.pending.val,
    content=(
      #|Some("Ctrl-X")
    ),
  )
  inspect(f.take_log(), content="reset Ctrl-X, save")
  // An unmatched continuation falls back to the key alone.
  inspect(f.key("Enter"), content="handled Enter found consumed")
  inspect(f.take_log(), content="reset Ctrl-X, newline")
  // A character key ends the sequence at once, with Shift released.
  f.pending.val = Some("Ctrl-X")
  inspect(f.char("q"), content="handled Ctrl-X 'q' found consumed")
  debug_inspect(
    f.pending.val,
    content=(
      #|None
    ),
  )
  inspect(f.take_log(), content="(shift released), quote")
  f.pending.val = Some("Ctrl-X")
  inspect(f.char("a"), content="handled 'a' found consumed")
  debug_inspect(
    f.pending.val,
    content=(
      #|None
    ),
  )
  inspect(f.take_log(), content="(shift released), comment")
}

///|
test "Shift prefers a Shift- binding, then extends a motion" {
  let f = Fixture::new()
  inspect(f.key("Tab", shift=true), content="handled Shift-Tab found consumed")
  inspect(f.take_log(), content="(shift released), indentLess")
  // No Shift-Left binding: the motion runs with Shift held, extending the
  // selection.
  inspect(f.key("Left", shift=true), content="handled Left found consumed")
  inspect(f.take_log(), content="goCharLeft")
  // Shift-Enter is not a motion: nothing runs.
  inspect(f.key("Enter", shift=true), content="none Enter")
  inspect(f.take_log(), content="")
  // With a sequence pending, Shift gets no special treatment.
  f.pending.val = Some("Ctrl-X")
  inspect(f.key("Enter", shift=true), content="handled Enter found consumed")
  inspect(f.take_log(), content="reset Ctrl-X, newline")
}
