// EVENT HANDLING: a lightweight event framework for editor objects.

///|
pub fn[A] Emitter::new() -> Emitter[A] {
  { handlers: Map([]), }
}

///|
pub fn[A] Emitter::on(
  self : Emitter[A],
  ty : String,
  f : (Array[A]) -> Unit,
) -> Unit {
  match self.handlers.get(ty) {
    Some(arr) => {
      // Copy on write, so that signalling while handlers change is safe.
      let copy = arr.copy()
      copy.push(f)
      self.handlers[ty] = copy
    }
    None => self.handlers[ty] = [f]
  }
}

///|
pub fn[A] Emitter::off(
  self : Emitter[A],
  ty : String,
  f : (Array[A]) -> Unit,
) -> Unit {
  match self.handlers.get(ty) {
    Some(arr) => {
      let index = index_of_phys(arr, f)
      if index > -1 {
        let copy = arr.copy()
        copy.remove(index) |> ignore
        self.handlers[ty] = copy
      }
    }
    None => ()
  }
}

///|
pub fn[A] Emitter::get_handlers(
  self : Emitter[A],
  ty : String,
) -> Array[(Array[A]) -> Unit] {
  match self.handlers.get(ty) {
    Some(arr) => arr
    None => []
  }
}

///|
pub fn[A] Emitter::has_handler(self : Emitter[A], ty : String) -> Bool {
  self.get_handlers(ty).length() > 0
}

///|
pub fn[A] Emitter::signal(
  self : Emitter[A],
  ty : String,
  args : Array[A],
) -> Unit {
  let handlers = self.get_handlers(ty)
  for h in handlers {
    h(args)
  }
}

///|
fn[A] opt_emitter_has(e : Emitter[A]?, ty : String) -> Bool {
  match e {
    Some(e) => e.has_handler(ty)
    None => false
  }
}

///|
fn Line::get_emitter(self : Line) -> Emitter[DocEvArg] {
  match self.emitter {
    Some(e) => e
    None => {
      let e = Emitter::new()
      self.emitter = Some(e)
      e
    }
  }
}

///|
/// Register an event handler on an editor. Returns the handler, which can
/// be passed to `off`.
pub fn Editor::on(self : Editor, ty : String, f : Handler) -> Handler {
  self.emitter.on(ty, f)
  f
}

///|
pub fn Editor::off(self : Editor, ty : String, f : Handler) -> Unit {
  self.emitter.off(ty, f)
}

///|
pub fn Doc::on(self : Doc, ty : String, f : DocHandler) -> DocHandler {
  self.emitter.on(ty, f)
  f
}

///|
pub fn Doc::off(self : Doc, ty : String, f : DocHandler) -> Unit {
  self.emitter.off(ty, f)
}

///|
pub fn Line::on(self : Line, ty : String, f : DocHandler) -> DocHandler {
  self.get_emitter().on(ty, f)
  f
}

///|
pub fn Line::off(self : Line, ty : String, f : DocHandler) -> Unit {
  self.get_emitter().off(ty, f)
}

///|
pub fn TextMarker::on(
  self : TextMarker,
  ty : String,
  f : DocHandler,
) -> DocHandler {
  self.emitter.on(ty, f)
  f
}

///|
pub fn TextMarker::off(self : TextMarker, ty : String, f : DocHandler) -> Unit {
  self.emitter.off(ty, f)
}

///|
pub fn LineWidget::on(
  self : LineWidget,
  ty : String,
  f : DocHandler,
) -> DocHandler {
  self.emitter.on(ty, f)
  f
}

///|
pub fn LineWidget::off(self : LineWidget, ty : String, f : DocHandler) -> Unit {
  self.emitter.off(ty, f)
}

///|
/// Signal an event on an editor.
pub fn Editor::signal(self : Editor, ty : String, args : Array[EvArg]) -> Unit {
  self.emitter.signal(ty, args)
}

///|
/// The DOM events that CodeMirror handles can be overridden by registering
/// a handler on the editor for the event name, and preventDefault-ing the
/// event in that handler.
pub fn signal_dom_event(
  cm : Editor,
  e : @js.Event,
  override_? : String,
) -> Bool {
  let ty = match override_ {
    Some(o) => o
    None => e.type_()
  }
  cm.emitter.signal(ty, [Ed(cm), Ev(e)])
  e.default_prevented() || e.codemirror_ignore()
}

///|
pub fn signal_dom_event_name(cm : Editor, name : String) -> Bool {
  signal_dom_event(cm, @js.Event::new_fake(name))
}

///|
fn signal_cursor_activity(cm : Editor) -> Unit {
  let arr = cm.emitter.get_handlers("cursorActivity")
  if arr.length() == 0 {
    return
  }
  guard cm.cur_op is Some(op) else { return }
  let set = match op.cursor_activity_handlers {
    Some(s) => s
    None => {
      let s = []
      op.cursor_activity_handlers = Some(s)
      s
    }
  }
  for h in arr {
    if index_of_phys(set, h) == -1 {
      set.push(h)
    }
  }
}

// ---- Operation groups ----------------------------------------------------

///|
let operation_group : Ref[OpGroup?] = { val: None, }

///|
fn push_operation(op : Operation) -> Unit {
  match operation_group.val {
    Some(g) => g.ops.push(op)
    None => {
      let g = { ops: [op], delayed_callbacks: [], }
      operation_group.val = Some(g)
      op.owns_group = Some(g)
    }
  }
}

///|
fn fire_callbacks_for_ops(group : OpGroup) -> Unit {
  // Calls delayed callbacks and cursorActivity handlers until no new ones
  // appear.
  let callbacks = group.delayed_callbacks
  let mut i = 0
  while true {
    while i < callbacks.length() {
      callbacks[i]()
      i += 1
    }
    for op in group.ops {
      match op.cursor_activity_handlers {
        Some(hs) =>
          while op.cursor_activity_called < hs.length() {
            let h = hs[op.cursor_activity_called]
            op.cursor_activity_called += 1
            h([Ed(op.cm)])
          }
        None => ()
      }
    }
    if i >= callbacks.length() {
      break
    }
  }
}

///|
fn finish_operation(op : Operation, end_cb : (OpGroup) -> Unit) -> Unit {
  guard op.owns_group is Some(group) else { return }
  @js.try_finally(() => fire_callbacks_for_ops(group), () => {
    operation_group.val = None
    end_cb(group)
  })
}

///|
let orphan_delayed_callbacks : Ref[Array[() -> Unit]?] = { val: None, }

///|
/// Schedule handlers to be run when the current operation ends (or on a
/// timeout when no operation is active).
pub fn[A] signal_later(
  emitter : Emitter[A],
  ty : String,
  args : Array[A],
) -> Unit {
  let arr = emitter.get_handlers(ty)
  if arr.length() == 0 {
    return
  }
  let list = match operation_group.val {
    Some(g) => g.delayed_callbacks
    None =>
      match orphan_delayed_callbacks.val {
        Some(l) => l
        None => {
          let l = []
          orphan_delayed_callbacks.val = Some(l)
          ignore(@js.set_timeout(fire_orphan_delayed, 0))
          l
        }
      }
  }
  for h in arr {
    list.push(() => h(args))
  }
}

///|
fn fire_orphan_delayed() -> Unit {
  match orphan_delayed_callbacks.val {
    Some(delayed) => {
      orphan_delayed_callbacks.val = None
      for f in delayed {
        f()
      }
    }
    None => ()
  }
}

///|
fn signal_later_line(line : Line, ty : String, args : Array[DocEvArg]) -> Unit {
  match line.emitter {
    Some(e) => signal_later(e, ty, args)
    None => ()
  }
}

///|
/// The same argument as one of the editor's event arguments, for forwarding
/// a document-side event to the editor.
pub fn DocEvArg::to_ev_arg(self : DocEvArg) -> EvArg {
  match self {
    DocArg(d) => DocArg(d)
    Change(c) => Change(c)
    BeforeChangeArg(bc) => BeforeChangeArg(bc)
    BeforeSel(bs) => BeforeSel(bs)
    LineArg(l) => LineArg(l)
    PosArg(p) => PosArg(p)
  }
}
