// Keyboard event handling.

///|
/// Run a handler that was bound to a key.
fn do_handle_binding(
  cm : Editor,
  bound : KeyBinding[Editor],
  drop_shift : Bool,
) -> Bool {
  let f = match bound {
    Cmd(name) =>
      match find_command(name) {
        Some(f) => f
        None => return false
      }
    Fn(f) => f
    _ => return false
  }
  // Ensure previous input has been read, so that the handler sees a
  // consistent view of the document
  cm.display.input.ensure_polled()
  let prev_shift = cm.display.shift
  if cm.is_read_only() {
    cm.state.suppress_edits = true
  }
  if drop_shift {
    cm.display.shift = false
  }
  let done = try {
    f(cm)
    true
  } catch {
    _ => false
  }
  cm.display.shift = prev_shift
  cm.state.suppress_edits = false
  done
}

///|
fn lookup_key_for_editor(
  cm : Editor,
  name : String,
  handle : (KeyBinding[Editor]) -> Bool,
) -> LookupResult? {
  for m in cm.state.key_maps {
    match lookup_key(name, Inline(m), handle, cm) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  match cm.options.extra_keys {
    Some(ek) =>
      match lookup_key(name, Inline(ek), handle, cm) {
        Some(r) => return Some(r)
        None => ()
      }
    None => ()
  }
  lookup_key(name, Named(cm.options.key_map), handle, cm)
}

///|
let stop_seq : Delayed = Delayed::new()

///|
let quote_end_re : @js.RegExp = @js.RegExp::new("'$")

///|
/// Note that, despite the name, this function is also used to check for
/// bound mouse clicks.
fn dispatch_key(
  cm : Editor,
  name : String,
  e : @js.Event,
  handle : (KeyBinding[Editor]) -> Bool,
) -> Bool {
  match cm.state.key_seq {
    Some(seq) => {
      if is_modifier_key_name(name) {
        return true
      }
      if quote_end_re.matches(name) {
        cm.state.key_seq = None
      } else {
        stop_seq.set(50, () => {
          if cm.state.key_seq == Some(seq) {
            cm.state.key_seq = None
            cm.display.input.reset(false)
          }
        })
      }
      if dispatch_key_inner(cm, seq + " " + name, e, handle) {
        return true
      }
    }
    None => ()
  }
  dispatch_key_inner(cm, name, e, handle)
}

///|
fn dispatch_key_inner(
  cm : Editor,
  name : String,
  e : @js.Event,
  handle : (KeyBinding[Editor]) -> Bool,
) -> Bool {
  let result = lookup_key_for_editor(cm, name, handle)
  match result {
    Some(MultiKey) => cm.state.key_seq = Some(name)
    Some(Handled) =>
      signal_later(cm.emitter, "keyHandled", [Ed(cm), Str(name), Ev(e)])
    _ => ()
  }
  match result {
    Some(Handled) | Some(MultiKey) => {
      e.prevent_default()
      restart_blink(cm)
    }
    _ => ()
  }
  result is Some(_)
}

///|
let go_cmd_re : @js.RegExp = @js.RegExp::new("^go[A-Z]")

///|
/// Handle a key from the keydown event.
fn handle_key_binding(cm : Editor, e : @js.Event) -> Bool {
  guard key_name(e, no_shift=true) is Some(name) else { return false }
  if e.shift_key() && cm.state.key_seq is None {
    // First try to resolve full name (including 'Shift-'). Failing that,
    // see if there is a cursor-motion command (starting with 'go') bound to
    // the keyname without 'Shift-'.
    dispatch_key(cm, "Shift-" + name, e, b => do_handle_binding(cm, b, true)) ||
    dispatch_key(cm, name, e, b => {
      match b {
        Cmd(n) if go_cmd_re.matches(n) => do_handle_binding(cm, b, false)
        _ => false
      }
    })
  } else {
    dispatch_key(cm, name, e, b => do_handle_binding(cm, b, false))
  }
}

///|
/// Handle a key from the keypress event.
fn handle_char_binding(cm : Editor, e : @js.Event, ch : String) -> Bool {
  dispatch_key(cm, "'" + ch + "'", e, b => do_handle_binding(cm, b, true))
}

///|
let crosshair_re : @js.RegExp = @js.RegExp::new("\\bCodeMirror-crosshair\\b")

///|
fn on_key_down(cm : Editor, e : @js.Event) -> Unit {
  if e.has_target() && !(e.target() == cm.display.input.get_field()) {
    return
  }
  cm.cur_op.unwrap().focus = active_elt(cm.root())
  if signal_dom_event(cm, e) {
    return
  }
  let code = e.key_code()
  cm.display.shift = code == 16 || e.shift_key()
  let handled = handle_key_binding(cm, e)
  if gecko && !mac && !handled && code == 46 && e.shift_key() && !e.ctrl_key() {
    ignore(@js.exec_command(@js.document(), "cut"))
  }
  // Turn mouse into crosshair when Alt is held on Mac.
  if code == 18 && !crosshair_re.matches(cm.display.line_div.class_name()) {
    show_cross_hair(cm)
  }
}

///|
fn show_cross_hair(cm : Editor) -> Unit {
  let line_div = cm.display.line_div
  add_class(line_div, "CodeMirror-crosshair")
  let doc = @js.document()
  fn up(e : @js.Event) -> Unit {
    if e.key_code() == 18 || !e.alt_key() {
      rm_class(line_div, "CodeMirror-crosshair")
      doc.remove_event_listener("keyup", up)
      doc.remove_event_listener("mouseover", up)
    }
  }

  doc.add_event_listener("keyup", up)
  doc.add_event_listener("mouseover", up)
}

///|
fn on_key_up(cm : Editor, e : @js.Event) -> Unit {
  if e.key_code() == 16 {
    cm.display.shift = false
  }
  ignore(signal_dom_event(cm, e))
}

///|
fn on_key_press(cm : Editor, e : @js.Event) -> Unit {
  if e.has_target() && !(e.target() == cm.display.input.get_field()) {
    return
  }
  if event_in_widget(cm.display, e) ||
    signal_dom_event(cm, e) ||
    (e.ctrl_key() && !e.alt_key()) ||
    (mac && e.meta_key()) {
    return
  }
  let ch = @js.str_from_code(e.char_code())
  // Some browsers fire keypress events for backspace
  if ch == "\u{08}" {
    return
  }
  if handle_char_binding(cm, e, ch) {
    return
  }
  cm.display.input.on_key_press(e)
}
