// Explicit teardown for hosts without a cycle-collecting garbage collector.
//
// The document's data structures link both ways, as upstream's do: the line
// tree (`Doc.root`/`Chunk.owner`, `Chunk.children`/`Chunk.parent`,
// `Chunk.lines`/`Line.parent`), marks (`Line.marked_spans` -> `TextMarker` ->
// `TextMarker.lines`), line widgets, linked documents, history entries that
// keep marked spans, and event handlers that capture the document. A
// JavaScript engine reclaims these cycles; the native backend counts
// references and does not, so a native host calls `Doc::dispose` when it is
// done with a document.

///|
/// Release the document's internal links so that its memory can be reclaimed
/// by a reference-counting backend. The document must not be displayed by an
/// editor. Linked documents are unlinked first (as `unlink_doc` does). After
/// disposal the document must not be used: its lines behave like deleted
/// lines (`line_no` gives `None`), its marks are cleared of their lines, and
/// all event handlers on it, its lines, marks and line widgets are removed.
pub fn Doc::dispose(self : Doc) -> Unit {
  if self.host is Some(_) {
    abort("Detach the document from its editor before disposing of it.")
  }
  for link in self.linked.copy() {
    self.unlink_doc(link.doc)
  }
  // A fresh array, not `clear()`: on the native backend, removing elements
  // from an array keeps references to them in its buffer, which would keep a
  // cycle through a linked document alive.
  self.linked = []
  self.history.done = []
  self.history.undone = []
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
