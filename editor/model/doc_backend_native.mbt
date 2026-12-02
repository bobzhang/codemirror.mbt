// The document code's backend operations on the native and Wasm-GC backends.

///|
/// Whether the space-separated `classes` contain `cls`, taken literally.
fn line_class_has(classes : String, cls : String) -> Bool {
  line_class_has_portable(classes, cls)
}

///|
/// Remove the first occurrence of `cls`, taken literally, from `classes`.
fn line_class_remove(classes : String, cls : String) -> String? {
  line_class_remove_portable(classes, cls)
}

///|
/// Tasks waiting for `run_deferred_tasks`.
let deferred_tasks : Array[() -> Unit] = []

///|
/// Run `f` soon, after the current work: it waits for the host to call
/// `run_deferred_tasks`. Running it inline instead would reorder events, since
/// callers schedule before they queue the work the task performs.
fn defer_soon(f : () -> Unit) -> Unit {
  deferred_tasks.push(f)
}

///|
/// Whether `run_deferred_tasks` is running.
let draining_deferred : Ref[Bool] = { val: false, }

///|
/// Run the tasks the document deferred (such as `signal_later` callbacks
/// fired outside an editor operation), including any they defer in turn. A
/// host without a JavaScript event loop calls this after handling each event.
/// A call from inside a task returns at once: the running drain takes the new
/// tasks after the current batch, so every listener sees events in order.
pub fn run_deferred_tasks() -> Unit {
  if draining_deferred.val {
    return
  }
  draining_deferred.val = true
  while deferred_tasks.length() > 0 {
    let tasks = deferred_tasks.copy()
    deferred_tasks.clear()
    for f in tasks {
      f()
    }
  }
  draining_deferred.val = false
}
