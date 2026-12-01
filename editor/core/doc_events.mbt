// Events of documents, lines, markers and line widgets (the model half of
// EVENT HANDLING; the editor's events are in events.mbt).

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
fn signal_later_line(line : Line, ty : String, args : Array[DocEvArg]) -> Unit {
  match line.emitter {
    Some(e) => signal_later(e, ty, args)
    None => ()
  }
}
