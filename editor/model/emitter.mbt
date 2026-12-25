// Event handlers by event type, for documents, lines, markers and line
// widgets (and the editor, with its own argument type).

///|
/// Event handlers by event type, called with arguments of type `A`.
pub struct Emitter[A] {
  handlers : Map[String, Array[(Array[A]) -> Unit]]
}

///|
#alias(new, pending_deprecated="Use `Emitter(...)` instead")
pub fn[A] Emitter::Emitter() -> Emitter[A] {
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
