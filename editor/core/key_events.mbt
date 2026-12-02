// Keyboard event handling.

///|
/// Run a handler that was bound to a key.
fn do_handle_binding(
  cm : Editor,
  bound : KeyBinding[Editor],
  drop_shift : Bool,
) -> Bool {
  guard resolve_binding(commands, bound) is Some(f) else { return false }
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
  lookup_key_stack(
    key_maps,
    cm.state.key_maps,
    () => cm.options.extra_keys,
    () => cm.options.key_map,
    name,
    handle,
    cm,
  )
}

///|
let stop_seq : Delayed = Delayed::new()

///|
/// Drop the pending sequence `seq` after a pause, unless another key has
/// changed it by then.
fn schedule_seq_reset(cm : Editor, seq : String) -> Unit {
  stop_seq.set(50, () => {
    if cm.state.key_seq.val == Some(seq) {
      cm.state.key_seq.val = None
      cm.display.input.reset(false)
    }
  })
}

///|
/// Act on a dispatch for the browser: for a handled key or a sequence prefix,
/// suppress the event's default action and restart the cursor blink; report
/// handled keys.
fn finish_dispatch(cm : Editor, r : KeyDispatchResult, e : @js.Event) -> Bool {
  if r.outcome is Some(Handled) {
    signal_later(cm.emitter, "keyHandled", [Ed(cm), Str(r.matched), Ev(e)])
  }
  if r.consumed() {
    e.prevent_default()
    restart_blink(cm)
  }
  r.found()
}

///|
/// Dispatch a key or mouse-button name for a browser event. Note that,
/// despite the name, this function is also used to check for bound mouse
/// clicks.
fn dispatch_key(
  cm : Editor,
  name : String,
  e : @js.Event,
  handle : (KeyBinding[Editor]) -> Bool,
) -> Bool {
  let r = dispatch_key_name(
    cm.state.key_seq,
    name,
    seq => schedule_seq_reset(cm, seq),
    n => lookup_key_for_editor(cm, n, handle),
  )
  finish_dispatch(cm, r, e)
}

///|
/// Handle a key from the keydown event.
fn handle_key_binding(cm : Editor, e : @js.Event) -> Bool {
  guard key_name(e, no_shift=true) is Some(name) else { return false }
  let r = handle_key_name(
    cm.state.key_seq,
    name,
    e.shift_key(),
    seq => schedule_seq_reset(cm, seq),
    (n, handle) => lookup_key_for_editor(cm, n, handle),
    (b, drop_shift) => do_handle_binding(cm, b, drop_shift),
  )
  finish_dispatch(cm, r, e)
}

///|
/// Handle a key from the keypress event.
fn handle_char_binding(cm : Editor, e : @js.Event, ch : String) -> Bool {
  let r = handle_char_name(
    cm.state.key_seq,
    ch,
    seq => schedule_seq_reset(cm, seq),
    (n, handle) => lookup_key_for_editor(cm, n, handle),
    (b, drop_shift) => do_handle_binding(cm, b, drop_shift),
  )
  finish_dispatch(cm, r, e)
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
