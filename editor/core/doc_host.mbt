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
impl DocHost for Editor with fn in_operation(self) {
  self.cur_op is Some(_)
}

///|
impl DocHost for Editor with fn run_in_operation(self, f) {
  run_in_op(self, f)
}

///|
impl DocHost for Editor with fn operation_id(self) {
  self.cur_op.map(op => op.id)
}

///|
impl DocHost for Editor with fn suppress_edits(self) {
  self.state.suppress_edits
}

///|
impl DocHost for Editor with fn has_handler(self, ty) {
  self.emitter.has_handler(ty)
}

///|
impl DocHost for Editor with fn signal_before_change(self, obj) {
  self.emitter.signal("beforeChange", [Ed(self), BeforeChangeArg(obj)])
}

///|
impl DocHost for Editor with fn signal_before_selection_change(self, obj) {
  self.emitter.signal("beforeSelectionChange", [Ed(self), BeforeSel(obj)])
}

///|
impl DocHost for Editor with fn change_canceled(self) {
  self.cur_op.unwrap().update_input = 2
}

///|
impl DocHost for Editor with fn selection_changed(self) {
  let op = self.cur_op.unwrap()
  op.update_input = 1
  op.selection_changed = true
  signal_cursor_activity(self)
}

///|
impl DocHost for Editor with fn marker_maybe_unhidden(self, marker) {
  match self.cur_op {
    Some(op) => {
      let hidden = op.maybe_hidden_markers
      if hidden is None || index_of_phys(hidden.unwrap(), marker) == -1 {
        match op.maybe_unhidden_markers {
          Some(arr) => arr.push(marker)
          None => op.maybe_unhidden_markers = Some([marker])
        }
      }
    }
    None => ()
  }
}

///|
impl DocHost for Editor with fn marker_maybe_hidden(self, marker) {
  match self.cur_op {
    Some(op) =>
      match op.maybe_hidden_markers {
        Some(arr) => arr.push(marker)
        None => op.maybe_hidden_markers = Some([marker])
      }
    None => ()
  }
}

///|
impl DocHost for Editor with fn start_operation(self) {
  start_operation(self)
}

///|
impl DocHost for Editor with fn end_operation(self) {
  end_operation(self)
}

///|
impl DocHost for Editor with fn selections_may_touch(self) {
  self.options.selections_may_touch
}

///|
impl DocHost for Editor with fn history_event_delay(self) {
  self.options.history_event_delay.to_double()
}

///|
impl DocHost for Editor with fn whole_line_update_before(self) {
  self.options.whole_line_update_before
}

///|
impl DocHost for Editor with fn shift_held(self) {
  self.display.shift
}

///|
impl DocHost for Editor with fn cursor_hidden(self) {
  self.options.read_only == "nocursor"
}

///|
impl DocHost for Editor with fn scroll_range_into_view(self, from, to) {
  self.scroll_range_into_view(from, to)
}

///|
impl DocHost for Editor with fn ensure_cursor_visible(self) {
  ensure_cursor_visible(self)
}

///|
impl DocHost for Editor with fn scroll_to_top(self) {
  scroll_to_coords(self, Some(0.0), Some(0.0))
}

///|
impl DocHost for Editor with fn line_changed(self, n, ty) {
  reg_line_change(self, n, ty)
}

///|
impl DocHost for Editor with fn lines_changed(self, from, to) {
  reg_change(self, from~, to~)
}

///|
impl DocHost for Editor with fn lines_shifted(self, first, distance) {
  reg_change(self, from=first, to=first - distance, lendiff=distance)
  let d = self.display
  for l in d.view_from..<d.view_to {
    reg_line_change(self, l, "gutter")
  }
}

///|
impl DocHost for Editor with fn direction_changed(self) {
  direction_changed(self)
}

///|
impl DocHost for Editor with fn text_height(self) {
  text_height(self.display)
}

///|
impl DocHost for Editor with fn is_longest_line(self, line) {
  !self.options.line_wrapping &&
  (match self.display.max_line {
    Some(ml) => physical_equal(visual_line(line), ml)
    None => false
  })
}

///|
impl DocHost for Editor with fn longest_line_may_change(self) {
  self.cur_op.unwrap().update_max_line = true
}

///|
impl DocHost for Editor with fn collapsed_lines_revealed(self, lines) {
  if !self.options.line_wrapping {
    for l in lines {
      let visual = visual_line(l)
      let len = line_length(visual)
      if len > self.display.max_line_length {
        self.display.max_line = Some(visual)
        self.display.max_line_length = len
        self.display.max_line_changed = true
      }
    }
  }
}

///|
impl DocHost for Editor with fn recheck_selection(self) {
  re_check_selection(self.doc)
}

///|
impl DocHost for Editor with fn marker_changed(self, marker, line) {
  run_in_op(self, () => {
    let line_n = line_no_(line)
    match find_view_for_line(self, line_n) {
      Some(view) => {
        clear_line_measurement_cache_for(view)
        let op = self.cur_op.unwrap()
        op.selection_changed = true
        op.force_update = true
      }
      None => ()
    }
    self.cur_op.unwrap().update_max_line = true
    if !line_is_hidden(marker.doc, line) &&
      marker.widget_height is Some(old_height) {
      marker.widget_height = None
      let d_height = marker_widget_height(marker) - old_height
      if d_height != 0.0 {
        update_line_height(line, line.height + d_height)
      }
    }
    signal_later(self.emitter, "markerChanged", [Ed(self), Marker(marker)])
  })
}

///|
impl DocHost for Editor with fn signal_marker_added(self, marker) {
  signal_later(self.emitter, "markerAdded", [Ed(self), Marker(marker)])
}

///|
impl DocHost for Editor with fn signal_marker_cleared(self, marker, min, max) {
  signal_later(self.emitter, "markerCleared", [
    Ed(self),
    Marker(marker),
    match min {
      Some(m) => IntArg(m)
      None => Null
    },
    match max {
      Some(m) => IntArg(m)
      None => Null
    },
  ])
}

///|
impl DocHost for Editor with fn apply_change(self, change, spans) {
  make_change_single_doc_in_editor(self, change, spans)
}

///|
impl DocHost for Editor with fn measure_marker_widget(self, node) {
  if !contains(@js.document().body().unwrap(), node) {
    ignore(
      remove_children_and_add(
        self.display.measure,
        elt("div", children=[node], style="position: relative;"),
      ),
    )
  }
  match node.parent_node() {
    Some(p) => p.offset_height()
    None => 0.0
  }
}

///|
impl DocHost for Editor with fn measure_line_widget(self, widget) {
  if !contains(@js.document().body().unwrap(), widget.node) {
    let mut parent_style = "position: relative;"
    if widget.cover_gutter {
      parent_style = parent_style +
        "margin-left: -" +
        px(self.display.gutters.offset_width()) +
        ";"
    }
    if widget.no_h_scroll {
      parent_style = parent_style +
        "width: " +
        px(self.display.wrapper.client_width()) +
        ";"
    }
    ignore(
      remove_children_and_add(
        self.display.measure,
        elt("div", children=[widget.node], style=parent_style),
      ),
    )
  }
  match widget.node.parent_node() {
    Some(p) => p.offset_height()
    None => 0.0
  }
}

///|
impl DocHost for Editor with fn line_widget_cleared(
  self,
  widget,
  line,
  no,
  height,
) {
  run_in_op(self, () => {
    adjust_scroll_when_above_visible(self, line, -height)
    reg_line_change(self, no, "widget")
  })
  signal_later(self.emitter, "lineWidgetCleared", [
    Ed(self),
    Widget(widget),
    IntArg(no),
  ])
}

///|
impl DocHost for Editor with fn line_widget_changed(self, widget, line, diff) {
  run_in_op(self, () => {
    self.cur_op.unwrap().force_update = true
    adjust_scroll_when_above_visible(self, line, diff)
    signal_later(self.emitter, "lineWidgetChanged", [
      Ed(self),
      Widget(widget),
      IntArg(line_no_(line)),
    ])
  })
}

///|
impl DocHost for Editor with fn widgets_need_alignment(self) {
  self.display.align_widgets = true
}

///|
impl DocHost for Editor with fn line_widget_added(self, added, above_visible) {
  if above_visible {
    add_to_scroll_top(self, added)
  }
  self.cur_op.unwrap().force_update = true
}

///|
impl DocHost for Editor with fn signal_line_widget_added(self, widget, no) {
  signal_later(self.emitter, "lineWidgetAdded", [
    Ed(self),
    Widget(widget),
    IntArg(no),
  ])
}

///|
/// Attach a document to an editor.
fn attach_doc(cm : Editor, doc : Doc) -> Unit {
  if doc.cm is Some(_) {
    abort("This document is already in use.")
  }
  cm.doc = doc
  doc.cm = Some(cm)
  estimate_line_heights(cm)
  load_mode(cm)
  set_direction_class(cm)
  cm.options.direction = doc.direction
  if !cm.options.line_wrapping {
    find_max_line(cm)
  }
  cm.options.mode = doc.mode_option
  reg_change(cm)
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
