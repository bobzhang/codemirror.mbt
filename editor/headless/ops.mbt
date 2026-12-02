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
}

///|
fn Ops::new(line_height : Double) -> Ops {
  { depth: 0, id: 0, shift: false, suppress: false, doc: None, line_height, }
}

///|
/// Run `f` in an operation, starting one if none is in progress.
fn Ops::run(self : Ops, f : () -> Unit) -> Unit {
  if self.depth > 0 {
    f()
  } else {
    self.start()
    defer self.finish()
    f()
  }
}

///|
fn Ops::start(self : Ops) -> Unit {
  if self.depth == 0 {
    self.id += 1
  }
  self.depth += 1
}

///|
fn Ops::finish(self : Ops) -> Unit {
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
impl @model.DocHost for Ops with fn marker_maybe_unhidden(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn marker_maybe_hidden(_, _) {
  ()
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
impl @model.DocHost for Ops with fn recheck_selection(_) {
  ()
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
  @model.update_doc(doc, change, spans, None)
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
