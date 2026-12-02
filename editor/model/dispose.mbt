// Explicit teardown for hosts without a cycle-collecting garbage collector.
//
// The document's data structures link both ways, as upstream's do: the line
// tree (`Doc.root`/`Chunk.owner`, `Chunk.children`/`Chunk.parent`,
// `Chunk.lines`/`Line.parent`), marks (`Line.marked_spans` -> `TextMarker` ->
// `TextMarker.lines`), line widgets, history entries that keep marked spans,
// and event handlers that capture the document. A JavaScript engine reclaims
// these cycles; the native backend counts references and, by default, does
// not, so a native host calls `Doc::dispose` when it is done with a document.
// HANDOFF.md lists the cycles it does not cover.

///|
/// Release the document's internal links so that a reference-counting backend
/// can reclaim it. The document must not be displayed by an editor or linked
/// to other documents (call `unlink_doc` first). Run `run_deferred_tasks`
/// before disposing, since queued events still reach their handlers.
///
/// Afterwards the document must not be used: its lines behave like deleted
/// lines (`line_no` gives `None`), its marks cover no lines, and the event
/// handlers on it, its lines, marks and line widgets are removed. Its history
/// is replaced, not cleared, since documents it was linked to may share it.
pub fn Doc::dispose(self : Doc) -> Unit {
  if self.host is Some(_) {
    abort("Detach the document from its editor before disposing of it.")
  }
  if self.linked.length() > 0 {
    abort(
      "Unlink the document from its linked documents before disposing of it.",
    )
  }
  // A fresh array: on the native backend, `unlink_doc`'s `remove` leaves a
  // reference to the removed link in the array's buffer.
  self.linked = []
  self.history = History::new(None)
  dispose_chunk(self.root)
  self.root.owner = None
  self.emitter.handlers.clear()
}

///|
fn dispose_chunk(chunk : Chunk) -> Unit {
  for line in chunk.lines {
    dispose_line(line)
  }
  for child in chunk.children {
    dispose_chunk(child)
    child.parent = None
  }
}

///|
fn dispose_line(line : Line) -> Unit {
  match line.marked_spans {
    Some(spans) =>
      for span in spans {
        let marker = span.marker
        marker.lines.clear()
        marker.emitter.handlers.clear()
        marker.parent = None
        marker.primary = None
        marker.shared_markers = None
      }
    None => ()
  }
  line.marked_spans = None
  match line.widgets {
    Some(widgets) =>
      for widget in widgets {
        widget.line = None
        widget.emitter.handlers.clear()
      }
    None => ()
  }
  line.widgets = None
  line.emitter = None
  line.parent = None
}
