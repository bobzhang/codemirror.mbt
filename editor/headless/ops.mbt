// The document host of a headless editor: operations, so that one command's
// changes form one history event, and the input state the document reads.
// Nothing is displayed, so the display hooks do nothing.

///|
struct Ops {
  /// Nesting depth of the operation in progress (0 when none).
  mut depth : Int32
  /// The id of the operation in progress, or the last one.
  mut id : Int32
  /// Whether Shift is held (motion extends the selection).
  mut shift : Bool
  /// Whether edits are refused (a read-only editor's commands).
  mut suppress : Bool
  /// The document, while attached (a cycle that `Editor::dispose` breaks).
  mut doc : @model.Doc?
  /// The height of a line.
  line_height : Double
  /// Document events deferred to the end of the outermost operation, when
  /// this host's operation owns the batch (not when it joined another's).
  mut batch : Array[() -> Unit]?
  /// Markers that may have lost or regained their last line this operation.
  maybe_hidden : Array[@model.TextMarker]
  maybe_unhidden : Array[@model.TextMarker]
}

///|
fn Ops::new(line_height : Double) -> Ops {
  {
    depth: 0,
    id: 0,
    shift: false,
    suppress: false,
    doc: None,
    line_height,
    batch: None,
    maybe_hidden: [],
    maybe_unhidden: [],
  }
}

///|
/// Run `f` in an operation, starting one if none is in progress.
fn Ops::run(self : Ops, f : () -> Unit) -> Unit {
  self.run_raise(() => f()) catch {
    _ => ()
  }
}

///|
/// `run` for work that may raise; the operation ends either way.
fn Ops::run_raise(self : Ops, f : () -> Unit raise) -> Unit raise {
  if self.depth > 0 {
    f()
  } else {
    self.start()
    defer self.finish()
    f()
  }
}

///|
/// Start an operation. The outermost one gets a new id (one history event)
/// and collects the document's deferred events.
fn Ops::start(self : Ops) -> Unit {
  if self.depth == 0 {
    self.id += 1
    // Inside another host's operation, its batch collects the events.
    if @model.current_deferred_batch() is None {
      let batch = []
      self.batch = Some(batch)
      @model.set_deferred_batch(Some(batch))
    }
  }
  self.depth += 1
}

///|
/// End an operation. The outermost one delivers the deferred events first,
/// still inside the operation, so that events they cause join the batch.
fn Ops::finish(self : Ops) -> Unit {
  if self.depth == 1 {
    // Markers hidden or shown by the operation's edits, as the browser
    // editor reports them.
    for m in self.maybe_hidden {
      if m.lines().length() == 0 {
        m.emitter().signal("hide", [])
      }
    }
    for m in self.maybe_unhidden {
      if m.lines().length() > 0 {
        m.emitter().signal("unhide", [])
      }
    }
    self.maybe_hidden.clear()
    self.maybe_hidden.shrink_to_fit()
    self.maybe_unhidden.clear()
    self.maybe_unhidden.shrink_to_fit()
    match self.batch {
      Some(batch) => {
        let mut i = 0
        while i < batch.length() {
          batch[i]()
          i += 1
        }
      }
      None => ()
    }
    if self.batch is Some(_) {
      self.batch = None
      @model.set_deferred_batch(None)
    }
  }
  self.depth -= 1
}

///|
impl @model.DocHost for Ops with fn in_operation(self) {
  self.depth > 0
}

///|
impl @model.DocHost for Ops with fn run_in_operation(self, f) {
  self.start()
  defer self.finish()
  f()
}

///|
impl @model.DocHost for Ops with fn operation_id(self) {
  if self.depth > 0 {
    Some(self.id)
  } else {
    None
  }
}

///|
impl @model.DocHost for Ops with fn suppress_edits(self) {
  self.suppress
}

///|
impl @model.DocHost for Ops with fn has_handler(_, _) {
  false
}

///|
impl @model.DocHost for Ops with fn signal_before_change(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_before_selection_change(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn change_canceled(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn selection_changed(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn marker_maybe_unhidden(self, marker) {
  if self.depth > 0 &&
    !self.maybe_hidden.iter().any(m => physical_equal(m, marker)) {
    self.maybe_unhidden.push(marker)
  }
}

///|
impl @model.DocHost for Ops with fn marker_maybe_hidden(self, marker) {
  if self.depth > 0 {
    self.maybe_hidden.push(marker)
  }
}

///|
impl @model.DocHost for Ops with fn start_operation(self) {
  self.start()
}

///|
impl @model.DocHost for Ops with fn end_operation(self) {
  self.finish()
}

///|
impl @model.DocHost for Ops with fn selections_may_touch(_) {
  false
}

///|
/// CodeMirror's default `historyEventDelay`.
impl @model.DocHost for Ops with fn history_event_delay(_) {
  1250.0
}

///|
impl @model.DocHost for Ops with fn whole_line_update_before(_) {
  true
}

///|
impl @model.DocHost for Ops with fn shift_held(self) {
  self.shift
}

///|
impl @model.DocHost for Ops with fn cursor_hidden(_) {
  false
}

///|
impl @model.DocHost for Ops with fn scroll_range_into_view(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn ensure_cursor_visible(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn scroll_to_top(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn line_changed(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn lines_changed(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn lines_shifted(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn direction_changed(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn text_height(self) {
  self.line_height
}

///|
impl @model.DocHost for Ops with fn is_longest_line(_, _) {
  false
}

///|
impl @model.DocHost for Ops with fn longest_line_may_change(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn collapsed_lines_revealed(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn recheck_selection(self) {
  match self.doc {
    Some(doc) => @model.re_check_selection(doc)
    None => ()
  }
}

///|
impl @model.DocHost for Ops with fn marker_changed(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_marker_added(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_marker_cleared(_, _, _, _) {
  ()
}

///|
/// Apply the change as a document without an editor does: update the lines,
/// and move the highlighting frontier back to the change.
impl @model.DocHost for Ops with fn apply_change(self, change, spans) {
  guard self.doc is Some(doc) else { return }
  // New lines are a line high, or nothing inside a collapsed range.
  @model.update_doc(
    doc,
    change,
    spans,
    Some(line => {
      if @model.line_is_hidden(doc, line) {
        0.0
      } else {
        self.line_height
      }
    }),
  )
  @model.retreat_frontier(doc, change.from.line)
}

///|
impl @model.DocHost for Ops with fn measure_marker_widget(_, _) {
  0.0
}

///|
impl @model.DocHost for Ops with fn measure_line_widget(_, _) {
  0.0
}

///|
impl @model.DocHost for Ops with fn line_widget_cleared(_, _, _, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn line_widget_changed(_, _, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn widgets_need_alignment(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn line_widget_added(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_line_widget_added(_, _, _) {
  ()
}
