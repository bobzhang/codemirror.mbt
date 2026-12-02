// Key dispatch without a browser: from a key name (as CodeMirror spells it,
// "Ctrl-Left", "Shift-Tab", "'a'") to the binding that handles it, through
// the host's key maps and a pending multi-key sequence. The host turns its
// own key events into names and acts on the result: it suppresses its
// default action when a key was handled or started a sequence, reports
// handled keys, and resets a pending sequence after a pause.

///|
/// Look a key up in a host's key maps, in order: the maps added at run time,
/// the extra keys, then the configured map (by name).
pub fn[H] lookup_key_stack(
  table : KeyMapTable[H],
  added : Array[KeyMap[H]],
  extra : KeyMap[H]?,
  configured : String,
  name : String,
  handle : (KeyBinding[H]) -> Bool,
  host : H,
) -> LookupResult? {
  for m in added {
    match lookup_key(table, name, Inline(m), handle, host) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  match extra {
    Some(ek) =>
      match lookup_key(table, name, Inline(ek), handle, host) {
        Some(r) => return Some(r)
        None => ()
      }
    None => ()
  }
  lookup_key(table, name, Named(configured), handle, host)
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
  /// The pending sequence to drop after a short pause (CodeMirror waits
  /// 50 ms), unless another key has changed it by then.
  reset_after_pause : String?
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
pub fn dispatch_key_name(
  pending : Ref[String?],
  name : String,
  lookup : (String) -> LookupResult?,
) -> KeyDispatchResult {
  let mut reset_after_pause = None
  match pending.val {
    Some(seq) => {
      if is_modifier_key_name(name) {
        return {
          outcome: None,
          matched: name,
          swallowed: true,
          reset_after_pause: None,
        }
      }
      if name.has_suffix("'") {
        pending.val = None
      } else {
        reset_after_pause = Some(seq)
      }
      let full = seq + " " + name
      let r = lookup(full)
      if r is Some(_) {
        if r is Some(MultiKey) {
          pending.val = Some(full)
        }
        return {
          outcome: r,
          matched: full,
          swallowed: false,
          reset_after_pause,
        }
      }
    }
    None => ()
  }
  let r = lookup(name)
  if r is Some(MultiKey) {
    pending.val = Some(name)
  }
  { outcome: r, matched: name, swallowed: false, reset_after_pause, }
}

///|
/// Dispatch a key press by name (without "Shift-"). With Shift held and no
/// sequence pending, an explicit "Shift-" binding runs with Shift released;
/// failing that, a cursor-motion command bound to the plain key runs with
/// Shift held, so it extends the selection. `run(binding, drop_shift)` runs
/// a binding and says whether it handled the key.
pub fn[H] handle_key_name(
  pending : Ref[String?],
  name : String,
  shift : Bool,
  lookup : (String, (KeyBinding[H]) -> Bool) -> LookupResult?,
  run : (KeyBinding[H], Bool) -> Bool,
) -> KeyDispatchResult {
  if shift && pending.val is None {
    let r = dispatch_key_name(pending, "Shift-" + name, n => {
      lookup(n, b => run(b, true))
    })
    if r.found() {
      return r
    }
    dispatch_key_name(pending, name, n => {
      lookup(n, b => {
        match b {
          Cmd(c) if is_motion_command(c) => run(b, false)
          _ => false
        }
      })
    })
  } else {
    dispatch_key_name(pending, name, n => lookup(n, b => run(b, false)))
  }
}

///|
/// Dispatch a typed character's binding (`'c'`), with Shift released.
pub fn[H] handle_char_name(
  pending : Ref[String?],
  ch : String,
  lookup : (String, (KeyBinding[H]) -> Bool) -> LookupResult?,
  run : (KeyBinding[H], Bool) -> Bool,
) -> KeyDispatchResult {
  dispatch_key_name(pending, "'" + ch + "'", n => lookup(n, b => run(b, true)))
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
