// Replays the command fixtures of editor/test/command_cases.js (generated as
// commands_parity_test.mbt) on a headless editor, step by step, as the
// browser runs them: key chords as keydown events, typed text one UTF-16
// unit per keypress, commands, selections, marks and key maps.

///|
#derive(Debug)
priv enum Binding {
  Run(String)
  Off
  PassOn
}

///|
#derive(Debug)
priv enum CommandStep {
  Key(String)
  Type(String)
  Cmd(String)
  MoveH(Int32, String)
  Sel(Array[(Int32, Int32, Int32, Int32)], Int32)
  Mark((Int32, Int32, Int32, Int32), is_atomic~ : Bool)
  KeyMap(Array[(String, Binding)])
  Fallthrough(String)
  SetCommand(String, String)
  Undo
  Redo
}

///|
#derive(Eq, Debug)
priv struct Expected {
  value : String
  sel : Array[(Int32, Int32, String?, Int32, Int32, String?)]
  primary : Int32
  history : (Int32, Int32)
  prevented : Bool?
}

///|
fn sticky_name(s : @selection.Sticky?) -> String? {
  match s {
    Some(Before) => Some("before")
    Some(After) => Some("after")
    None => None
  }
}

///|
fn observe(ed : @headless.Editor, prevented : Bool?) -> Expected {
  let doc = ed.doc()
  {
    value: doc.get_value(),
    sel: doc
    .list_selections()
    .map(r => {
      (
        r.anchor.line,
        r.anchor.ch,
        sticky_name(r.anchor.sticky),
        r.head.line,
        r.head.ch,
        sticky_name(r.head.sticky),
      )
    }),
    primary: doc.sel.prim_index(),
    history: doc.history_size(),
    prevented,
  }
}

///|
/// The browser's key name for a chord: the key, with Alt, Ctrl and Cmd
/// prepended in that order (Shift is passed separately).
fn chord(step : String) -> (String, Bool) {
  let parts = step.split("-").map(p => p.to_owned()).collect()
  let mut name = parts[parts.length() - 1]
  let mods = parts[:parts.length() - 1]
  let has = (m : String) => mods.iter().any(x => x == m)
  if has("Alt") {
    name = "Alt-" + name
  }
  if has("Ctrl") {
    name = "Ctrl-" + name
  }
  if has("Cmd") {
    name = "Cmd-" + name
  }
  (name, has("Shift"))
}

///|
/// Run one step; whether a key chord was consumed, for key steps.
fn run_step(
  ed : @headless.Editor,
  step : CommandStep,
  last_map : Ref[@commands.KeyMap[@headless.Editor]?],
  saved : Map[String, @commands.Command[@headless.Editor]?],
) -> Bool? raise {
  let doc = ed.doc()
  match step {
    Key(c) => {
      let (name, shift) = chord(c)
      let consumed = ed.press_key(name, shift~).consumed()
      no_binding_error(ed)
      return Some(consumed)
    }
    Type(text) => {
      for i in 0..<text.length() {
        ignore(ed.type_char(text.unsafe_view(start=i, end=i + 1).to_owned()))
      }
      no_binding_error(ed)
    }
    Cmd(name) => {
      // As the browser fixture: an unknown name is a broken fixture, and a
      // command's error propagates.
      guard @headless.get_command(name) is Some(_) else {
        fail("unknown command \{name}")
      }
      ed.exec_command(name)
    }
    MoveH(dir, unit) => @commands.move_h(ed, dir, unit)
    Sel(ranges, primary) =>
      doc.set_selections(
        ranges.map(r => {
          @selection.Range::new(
            @selection.Pos::new(r.0, r.1),
            @selection.Pos::new(r.2, r.3),
          )
        }),
        primary~,
      )
    Mark((fl, fc, tl, tc), is_atomic~) =>
      ignore(
        doc.mark_text(
          @selection.Pos::new(fl, fc),
          @selection.Pos::new(tl, tc),
          options=@model.MarkOptions::new(is_atomic~),
        ),
      )
    KeyMap(entries) => {
      let bindings : Map[String, @commands.KeyBinding[@headless.Editor]] = Map([])
      for entry in entries {
        bindings[entry.0] = match entry.1 {
          Run(name) => Cmd(name)
          Off => Disabled
          PassOn => Fn(_ => raise @commands.Pass)
        }
      }
      let map = @commands.normalize_key_map(@commands.KeyMap::new(bindings))
      last_map.val = Some(map)
      ed.add_key_map(map)
    }
    Fallthrough(name) =>
      match last_map.val {
        Some(map) => map.set_dyn_fallthrough(() => [Named(name)])
        None => fail("no key map to change")
      }
    SetCommand(name, text) => {
      // Only existing commands, so that cleanup can restore them.
      guard @headless.get_command(name) is Some(_) else {
        fail("SetCommand on unknown command \{name}")
      }
      if !saved.contains(name) {
        saved[name] = @headless.get_command(name)
      }
      @headless.define_command(name, e => {
        @commands.CommandHost::doc(e).replace_selection(text)
      })
    }
    Undo => ed.operation(() => doc.undo())
    Redo => ed.operation(() => doc.redo())
  }
  None
}

///|
fn check_commands(
  value : String,
  mode~ : String,
  read_only~ : Bool,
  metrics~ : @headless.Metrics,
  setup : Array[CommandStep],
  steps : Array[CommandStep],
  expected : Array[Expected],
) -> Unit raise {
  let ed = @headless.Editor::new(
    value,
    mode=@mode.ModeSpec::new(mode),
    config=@mode.ModeConfig::new(indent_unit=2, tab_size=4),
    metrics~,
  )
  ed.set_key_map("pcDefault")
  ed.options().read_only = read_only
  let last_map : Ref[@commands.KeyMap[@headless.Editor]?] = { val: None, }
  let saved : Map[String, @commands.Command[@headless.Editor]?] = Map([])
  defer {
    // Commands are shared by every editor: restore any the fixture replaced.
    for name, prev in saved {
      match prev {
        Some(f) => @headless.define_command(name, f)
        None => ()
      }
    }
    ed.dispose()
  }
  for s in setup {
    ignore(run_step(ed, s, last_map, saved))
  }
  assert_eq(observe(ed, None), expected[0], msg="after setup")
  for i, s in steps {
    let prevented = run_step(ed, s, last_map, saved)
    let actual = observe(ed, prevented)
    if actual != expected[i + 1] {
      fail(
        "after step \{i} (\{Repr(s)}):\n  got      \{Repr(actual)}\n  expected \{Repr(expected[i + 1])}",
      )
    }
  }
}

///|
/// A key binding's error (other than Pass) breaks the replay, as an
/// exception breaks the browser fixture.
fn no_binding_error(ed : @headless.Editor) -> Unit raise {
  match ed.take_error() {
    Some(e) => fail("a key binding failed: \{e}")
    None => ()
  }
}
