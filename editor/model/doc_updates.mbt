// Operations through which the editor updates document data: the fields the
// editor owns (its host link, mode, highlighting caches, scroll position and
// measurements). Struct fields are read-only outside their package, so these
// are the editor's only write paths once the document model leaves core.

///|
/// Part of an editor's attachment protocol: record `host` as the editor that
/// displays this document. Aborts if another editor displays it. Applications
/// switch documents with `Editor::swap_doc`, which keeps the editor's side of
/// the link in step.
pub fn Doc::attach_host(self : Doc, host : &DocHost) -> Unit {
  if self.host is Some(_) {
    abort("This document is already in use.")
  }
  self.host = Some(host)
}

///|
/// Part of an editor's attachment protocol: the editor no longer displays this
/// document. Applications use `Editor::swap_doc`.
pub fn Doc::detach_host(self : Doc) -> Unit {
  self.host = None
}

///|
pub fn Doc::set_mode_option(self : Doc, spec : @mode.ModeSpec) -> Unit {
  self.mode_option = spec
}

///|
pub fn Doc::set_mode(self : Doc, mode : @mode.Mode) -> Unit {
  if !physical_equal(self.mode, mode) {
    // An exact replay in progress must not publish under the old mode.
    self.exact.generation += 1
  }
  self.mode = mode
}

///|
pub fn Doc::set_line_sep(self : Doc, sep : String?) -> Unit {
  self.line_sep = sep
}

///|
/// The first line whose mode state is not cached.
pub fn Doc::set_mode_frontier(self : Doc, line : Int32) -> Unit {
  self.mode_frontier = line
}

///|
/// The first line whose styles are not cached.
pub fn Doc::set_highlight_frontier(self : Doc, line : Int32) -> Unit {
  self.highlight_frontier = line
}

///|
pub fn Doc::set_scroll_top(self : Doc, top : Double) -> Unit {
  self.scroll_top = top
}

///|
pub fn Doc::set_scroll_left(self : Doc, left : Double) -> Unit {
  self.scroll_left = left
}

///|
/// The mode state after the line, cached by the highlighter.
pub fn Line::set_state_after(self : Line, state : SavedContext?) -> Unit {
  self.state_after = state
}

///|
/// The line's token styles, cached by the highlighter.
pub fn Line::set_styles(self : Line, styles : LineStyles?) -> Unit {
  self.styles = styles
}

///|
/// The line classes the mode asked for, cached by the highlighter.
pub fn Line::set_style_classes(self : Line, classes : StyleClasses?) -> Unit {
  self.style_classes = classes
}

///|
pub fn History::set_undo_depth(self : History, depth : Int32) -> Unit {
  self.undo_depth = depth
}

///|
/// Forget the origin of the last selection event, so the next selection
/// change starts a new history event.
pub fn History::clear_last_sel_origin(self : History) -> Unit {
  self.last_sel_origin = None
}

///|
/// The measured height of the marker's widget (`None` to measure again).
pub fn TextMarker::set_widget_height(self : TextMarker, h : Double?) -> Unit {
  self.widget_height = h
}

///|
/// The measured height of the line widget.
pub fn LineWidget::set_height(self : LineWidget, h : Double?) -> Unit {
  self.height = h
}

///|
/// Where `signal_later` collects callbacks while an editor operation is in
/// progress (`None` outside operations). The editor sets it when an operation
/// group starts and clears it when the group finishes.
pub fn set_deferred_batch(batch : Array[() -> Unit]?) -> Unit {
  deferred_batch.val = batch
}

///|
let operation_ids : Ref[Int32] = { val: 0, }

///|
/// A new operation id, unique among every host of every document: a history
/// event joins the previous one when their ids match, and linked documents
/// shown by different hosts share one history.
pub fn next_operation_id() -> Int32 {
  operation_ids.val += 1
  operation_ids.val
}

///|
/// The batch `signal_later` currently collects into, if an operation set
/// one: a host starting an operation inside another host's joins it.
pub fn current_deferred_batch() -> Array[() -> Unit]? {
  deferred_batch.val
}
