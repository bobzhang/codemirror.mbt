// The editor's implementation of `DocHost`, and attaching a document to an
// editor. This half stays in `core` when the document model moves.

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
      marker.set_widget_height(None)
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
  let node = node.node()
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
  let node = widget.node.node()
  if !contains(@js.document().body().unwrap(), node) {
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
        elt("div", children=[node], style=parent_style),
      ),
    )
  }
  match node.parent_node() {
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
  if doc.host is Some(_) {
    abort("This document is already in use.")
  }
  cm.doc = doc
  doc.set_host(Some(cm))
  set_doc_editor(doc, Some(cm))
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
