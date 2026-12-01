///|
/// What a document needs from the editor that displays it: running work
/// inside an editor operation, that operation's bookkeeping, and the editor's
/// own copies of document events. Document-side code reaches the editor only
/// through this trait (see `Doc::host`), so the document model can later move
/// out of `core` with the editor implementing the trait.
priv trait DocHost {
  /// Whether an editor operation is in progress.
  fn in_operation(Self) -> Bool
  /// Run `f` inside a new editor operation.
  fn run_in_operation(Self, () -> Unit) -> Unit
  /// The id of the operation in progress.
  fn operation_id(Self) -> Int32?
  /// Whether input handling has asked to ignore edits.
  fn suppress_edits(Self) -> Bool
  /// Whether the editor has a handler for the event.
  fn has_handler(Self, String) -> Bool
  /// Signal `beforeChange` on the editor.
  fn signal_before_change(Self, BeforeChange) -> Unit
  /// Signal `beforeSelectionChange` on the editor.
  fn signal_before_selection_change(Self, BeforeSelectionChange) -> Unit
  /// A `beforeChange` handler canceled the change: resync the input.
  fn change_canceled(Self) -> Unit
  /// The document's selection changed: update the input and the selection
  /// display, and signal `cursorActivity`.
  fn selection_changed(Self) -> Unit
  /// A marker gained its first line during the operation, so it may have
  /// become visible.
  fn marker_maybe_unhidden(Self, TextMarker) -> Unit
  /// A marker lost its last line during the operation, so it may have become
  /// hidden.
  fn marker_maybe_hidden(Self, TextMarker) -> Unit
  /// Start an operation; pair with `end_operation`.
  fn start_operation(Self) -> Unit
  /// End the operation started by `start_operation`.
  fn end_operation(Self) -> Unit
  // Options and input state
  /// The `selectionsMayTouch` option.
  fn selections_may_touch(Self) -> Bool
  /// The `historyEventDelay` option, in milliseconds.
  fn history_event_delay(Self) -> Double
  /// The `wholeLineUpdateBefore` option.
  fn whole_line_update_before(Self) -> Bool
  /// Whether Shift is held, which extends selections.
  fn shift_held(Self) -> Bool
  /// Whether the cursor is hidden (`readOnly: "nocursor"`).
  fn cursor_hidden(Self) -> Bool
  // Scrolling
  /// Scroll so that the range is visible.
  fn scroll_range_into_view(Self, Pos, Pos) -> Unit
  /// Scroll so that the cursor is visible.
  fn ensure_cursor_visible(Self) -> Unit
  /// Scroll to the top left.
  fn scroll_to_top(Self) -> Unit
  // Display
  /// Line `n` changed in the given way ("text", "gutter", "widget", ...).
  fn line_changed(Self, Int32, String) -> Unit
  /// Lines `[from, to)` changed.
  fn lines_changed(Self, Int32, Int32) -> Unit
  /// The document's lines moved by `distance` without changing, starting at
  /// line `first`.
  fn lines_shifted(Self, Int32, Int32) -> Unit
  /// The document's text direction changed.
  fn direction_changed(Self) -> Unit
  /// The height of a line of plain text.
  fn text_height(Self) -> Double
  /// Whether `line`'s visual line is the longest one shown. Always false
  /// when lines wrap; the visual line is only looked up when needed, since
  /// that can scan collapsed markers.
  fn is_longest_line(Self, Line) -> Bool
  /// The longest line may have changed.
  fn longest_line_may_change(Self) -> Unit
  /// Collapsed ranges on `lines` were removed, so their visual lines may now
  /// be the longest. Ignored when lines wrap.
  fn collapsed_lines_revealed(Self, Array[Line]) -> Unit
  /// Re-check the selection against atomic ranges.
  fn recheck_selection(Self) -> Unit
  /// A marker's widget changed: remeasure its line and signal
  /// `markerChanged`.
  fn marker_changed(Self, TextMarker, Line) -> Unit
  /// Signal `markerAdded` on the editor.
  fn signal_marker_added(Self, TextMarker) -> Unit
  /// Signal `markerCleared` on the editor with the marker's former first and
  /// last line.
  fn signal_marker_cleared(Self, TextMarker, Int32?, Int32?) -> Unit
  // Changes and widgets
  /// Apply a change to the document and update the editor for it: line
  /// heights, the longest line, highlighting, the display, and the `change`
  /// and `changes` events.
  fn apply_change(Self, ChangeObj, Array[Array[MarkedSpan]?]?) -> Unit
  /// Measure the height of a mark's replacement widget.
  fn measure_marker_widget(Self, ViewNode) -> Double
  /// Measure the height of a line widget.
  fn measure_line_widget(Self, LineWidget) -> Double
  /// A line widget of `height` was removed from line `n` (`line`).
  fn line_widget_cleared(Self, LineWidget, Line, Int32, Double) -> Unit
  /// A line widget on `line` changed height by `diff`.
  fn line_widget_changed(Self, LineWidget, Line, Double) -> Unit
  /// A line widget that ignores horizontal scrolling was added.
  fn widgets_need_alignment(Self) -> Unit
  /// A line widget added `added` height to a line, which lies above the
  /// visible area if `above_visible`.
  fn line_widget_added(Self, Double, Bool) -> Unit
  /// Signal `lineWidgetAdded` on the editor.
  fn signal_line_widget_added(Self, LineWidget, Int32) -> Unit
}

///|
/// The editor displaying this document, as seen by document-side code.
fn Doc::host(self : Doc) -> &DocHost? {
  self.cm.map(cm => cm as &DocHost)
}

///|
/// Run `f` inside an editor operation if the document is displayed and no
/// operation is in progress; otherwise run it directly.
fn Doc::ensure_operation(self : Doc, f : () -> Unit) -> Unit {
  match self.host() {
    Some(host) =>
      if host.in_operation() {
        f()
      } else {
        host.run_in_operation(f)
      }
    None => f()
  }
}

///|
/// `ensure_operation` for work that returns a value.
fn[T] Doc::ensure_operation_val(self : Doc, f : () -> T) -> T {
  match self.host() {
    Some(host) =>
      if host.in_operation() {
        f()
      } else {
        let result : Ref[T?] = { val: None, }
        host.run_in_operation(() => result.val = Some(f()))
        result.val.unwrap()
      }
    None => f()
  }
}

///|
/// Normalize ranges into a selection, letting them touch if the editor
/// displaying the document allows it.
fn Doc::normalize_selection(
  self : Doc,
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  let may_touch = match self.host() {
    Some(host) => host.selections_may_touch()
    None => false
  }
  normalize_ranges(ranges, prim_index, may_touch)
}
