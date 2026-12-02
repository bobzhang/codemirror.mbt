// Key dispatch without a browser: from a key name (as CodeMirror spells it,
// "Ctrl-Left", "Shift-Tab", "'a'") to the binding that handles it, through
// the host's key maps and a pending multi-key sequence. The host turns its
// own key events into names and acts on the result: it suppresses its
// default action when a key was handled or started a sequence, reports
// handled keys, and resets a pending sequence after a pause.

///|
/// Look a key up in a host's key maps, in order: the maps added at run time,
/// the extra keys, then the configured map (by name). Each tier is read only
/// when the lookup reaches it, so a binding that declines after changing the
/// maps (say, setting new extra keys) hands the key to the maps as they are
/// then.
pub fn[H] lookup_key_stack(
  table : KeyMapTable[H],
  added : Array[KeyMap[H]],
  extra : () -> KeyMap[H]?,
  configured : () -> String,
  name : String,
  handle : (KeyBinding[H]) -> Bool,
  host : H,
) -> LookupResult? {
  // Over the live array, as upstream does: a binding that adds or removes
  // maps and then declines shifts the walk. (A declining binding that
  // prepends a map moves its own map to the next index, so it runs again;
  // upstream does the same.)
  for i = 0; i < added.length(); i = i + 1 {
    match lookup_key(table, name, Inline(added[i]), handle, host) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  match extra() {
    Some(ek) =>
      match lookup_key(table, name, Inline(ek), handle, host) {
        Some(r) => return Some(r)
        None => ()
      }
    None => ()
  }
  lookup_key(table, name, Named(configured()), handle, host)
}

///|
/// What dispatching one key name did.
pub(all) struct KeyDispatchResult {
  /// The lookup outcome, or `None` if no map handled, disabled or claimed
  /// the key.
  outcome : LookupResult?
  /// The key name that produced the outcome (with the pending sequence
  /// prefixed when the sequence matched).
  matched : String
  /// A modifier key pressed during a pending sequence: swallowed, with no
  /// outcome, and the sequence still pending.
  swallowed : Bool
}

///|
/// Whether the host should treat the key as consumed: suppress its default
/// action, as upstream does for handled keys and sequence prefixes (but not
/// for a modifier swallowed by a pending sequence).
pub fn KeyDispatchResult::consumed(self : KeyDispatchResult) -> Bool {
  self.outcome is Some(Handled) || self.outcome is Some(MultiKey)
}

///|
/// Whether some map handled, disabled or claimed the key (or it was a
/// modifier swallowed by a pending sequence).
pub fn KeyDispatchResult::found(self : KeyDispatchResult) -> Bool {
  self.swallowed || self.outcome is Some(_)
}

///|
/// Dispatch one key name through `pending`, the key sequence waiting for its
/// next key: with a sequence pending, try the sequence extended by this key,
/// then the key alone. A key that starts or extends a sequence becomes the
/// pending one.
///
/// A key other than a character key (`'c'`) leaves the sequence pending:
/// `schedule_reset(seq)` is called first, before any binding runs, and the
/// host should drop `seq` after a short pause (CodeMirror waits 50 ms) if it
/// is still the pending one, replacing any reset scheduled earlier. A
/// binding that dispatches further keys schedules later resets, which then
/// win.
pub fn dispatch_key_name(
  pending : Ref[String?],
  name : String,
  schedule_reset : (String) -> Unit,
  lookup : (String) -> LookupResult?,
) -> KeyDispatchResult {
  match pending.val {
    Some(seq) => {
      if is_modifier_key_name(name) {
        return { outcome: None, matched: name, swallowed: true, }
      }
      if name.has_suffix("'") {
        pending.val = None
      } else {
        schedule_reset(seq)
      }
      let full = seq + " " + name
      let r = lookup(full)
      if r is Some(_) {
        if r is Some(MultiKey) {
          pending.val = Some(full)
        }
        return { outcome: r, matched: full, swallowed: false, }
      }
    }
    None => ()
  }
  let r = lookup(name)
  if r is Some(MultiKey) {
    pending.val = Some(name)
  }
  { outcome: r, matched: name, swallowed: false, }
}

///|
/// Dispatch a key press by name (without "Shift-"). With Shift held and no
/// sequence pending, an explicit "Shift-" binding runs with Shift released;
/// failing that, a cursor-motion command bound to the plain key runs with
/// Shift held, so it extends the selection. `run(binding, drop_shift)` runs
/// a binding and says whether it handled the key; `schedule_reset` is as
/// for `dispatch_key_name`.
pub fn[H] handle_key_name(
  pending : Ref[String?],
  name : String,
  shift : Bool,
  schedule_reset : (String) -> Unit,
  lookup : (String, (KeyBinding[H]) -> Bool) -> LookupResult?,
  run : (KeyBinding[H], Bool) -> Bool,
) -> KeyDispatchResult {
  if shift && pending.val is None {
    let r = dispatch_key_name(pending, "Shift-" + name, schedule_reset, n => {
      lookup(n, b => run(b, true))
    })
    if r.found() {
      return r
    }
    dispatch_key_name(pending, name, schedule_reset, n => {
      lookup(n, b => {
        match b {
          Cmd(c) if is_motion_command(c) => run(b, false)
          _ => false
        }
      })
    })
  } else {
    dispatch_key_name(pending, name, schedule_reset, n => {
      lookup(n, b => run(b, false))
    })
  }
}

///|
/// Dispatch a typed character's binding (`'c'`), with Shift released.
pub fn[H] handle_char_name(
  pending : Ref[String?],
  ch : String,
  schedule_reset : (String) -> Unit,
  lookup : (String, (KeyBinding[H]) -> Bool) -> LookupResult?,
  run : (KeyBinding[H], Bool) -> Bool,
) -> KeyDispatchResult {
  dispatch_key_name(pending, "'" + ch + "'", schedule_reset, n => {
    lookup(n, b => run(b, true))
  })
}

///|
/// The command a binding runs: its own function, or the named command from
/// `table`. `None` for a disabled or multi-key binding, or an unknown name.
pub fn[H] resolve_binding(
  table : CommandTable[H],
  binding : KeyBinding[H],
) -> Command[H]? {
  match binding {
    Cmd(name) => table.find(name)
    Fn(f) => Some(f)
    _ => None
  }
}
