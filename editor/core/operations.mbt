// Operations wrap a series of changes to the editor state so that display
// updates are batched and executed at once.

///|
let next_op_id : Ref[Int32] = { val: 0, }

///|
/// Start a new operation.
pub fn start_operation(cm : Editor) -> Unit {
  next_op_id.val += 1
  let op : Operation = {
    cm,
    view_changed: false,
    start_height: cm.doc.height(),
    force_update: false,
    update_input: 0,
    typing: false,
    change_objs: None,
    cursor_activity_handlers: None,
    cursor_activity_called: 0,
    selection_changed: false,
    update_max_line: false,
    scroll_left: None,
    scroll_top: None,
    scroll_to_pos: None,
    focus: None,
    id: next_op_id.val,
    must_update: false,
    update: None,
    updated_display: false,
    bar_measure: None,
    adjust_width_to: None,
    max_scroll_left: 0.0,
    prepared_selection: None,
    force_scroll: false,
    maybe_hidden_markers: None,
    maybe_unhidden_markers: None,
    owns_group: None,
  }
  cm.cur_op = Some(op)
  push_operation(op)
}

///|
/// Finish an operation, updating the display and signalling delayed events.
pub fn end_operation(cm : Editor) -> Unit {
  match cm.cur_op {
    Some(op) =>
      finish_operation(op, group => {
        for o in group.ops {
          o.cm.cur_op = None
        }
        end_operations(group)
      })
    None => ()
  }
}

///|
/// The DOM updates done when an operation finishes are batched so that the
/// minimum number of relayouts are required.
fn end_operations(group : OpGroup) -> Unit {
  let ops = group.ops
  for op in ops {
    end_operation_r1(op) // Read DOM
  }
  for op in ops {
    end_operation_w1(op) // Write DOM (maybe)
  }
  for op in ops {
    end_operation_r2(op) // Read DOM
  }
  for op in ops {
    end_operation_w2(op) // Write DOM (maybe)
  }
  for op in ops {
    end_operation_finish(op) // Read DOM
  }
}

///|
fn end_operation_r1(op : Operation) -> Unit {
  let cm = op.cm
  let display = cm.display
  maybe_clip_scrollbars(cm)
  if op.update_max_line {
    find_max_line(cm)
  }
  op.must_update = op.view_changed ||
    op.force_update ||
    op.scroll_top is Some(_) ||
    (match op.scroll_to_pos {
      Some(stp) =>
        stp.from.line < display.view_from || stp.to.line >= display.view_to
      None => false
    }) ||
    (display.max_line_changed && cm.options.line_wrapping)
  op.update = if op.must_update {
    Some(
      DisplayUpdate::new(
        cm,
        Some({ top: op.scroll_top, bottom: None, ensure: op.scroll_to_pos, }),
        op.force_update,
      ),
    )
  } else {
    None
  }
}

///|
fn end_operation_w1(op : Operation) -> Unit {
  op.updated_display = match op.update {
    Some(u) => op.must_update && update_display_if_needed(op.cm, u)
    None => false
  }
}

///|
fn end_operation_r2(op : Operation) -> Unit {
  let cm = op.cm
  let display = cm.display
  if op.updated_display {
    update_heights_in_viewport(cm)
  }
  let bar_measure = measure_for_scrollbars(cm)
  op.bar_measure = Some(bar_measure)

  // If the max line changed since it was last measured, measure it, and
  // ensure the document's width matches it.
  if display.max_line_changed && !cm.options.line_wrapping {
    match display.max_line {
      Some(ml) => {
        let adjust = measure_char(cm, ml, ml.text.length()).left + 3.0
        op.adjust_width_to = Some(adjust)
        cm.display.sizer_width = Some(adjust)
        bar_measure.scroll_width = dmax(
          display.scroller.client_width(),
          display.sizer.offset_left() +
          adjust +
          scroll_gap(cm) +
          cm.display.bar_width,
        )
        op.max_scroll_left = dmax(
          0.0,
          display.sizer.offset_left() + adjust - display_width(cm),
        )
      }
      None => ()
    }
  }
  if op.updated_display || op.selection_changed {
    op.prepared_selection = Some(display.input.prepare_selection())
  }
}

///|
fn end_operation_w2(op : Operation) -> Unit {
  let cm = op.cm
  match op.adjust_width_to {
    Some(a) => {
      cm.display.sizer.set_style("minWidth", px(a))
      if op.max_scroll_left < cm.doc.scroll_left {
        set_scroll_left(
          cm,
          dmin(cm.display.scroller.scroll_left(), op.max_scroll_left),
          is_scroller=true,
        )
      }
      cm.display.max_line_changed = false
    }
    None => ()
  }
  let take_focus = match (op.focus, active_elt(cm.root())) {
    (Some(f), Some(a)) => f == a
    _ => false
  }
  match op.prepared_selection {
    Some(ps) => cm.display.input.show_selection(ps, take_focus)
    None => ()
  }
  if op.updated_display || op.start_height != cm.doc.height() {
    update_scrollbars(cm, op.bar_measure)
  }
  if op.updated_display {
    set_document_height(cm, op.bar_measure.unwrap())
  }
  if op.selection_changed {
    restart_blink(cm)
  }
  if cm.state.focused && op.update_input != 0 {
    cm.display.input.reset(op.typing)
  }
  if take_focus {
    ensure_focus(op.cm)
  }
}

///|
fn end_operation_finish(op : Operation) -> Unit {
  let cm = op.cm
  let display = cm.display
  let doc = cm.doc
  if op.updated_display {
    post_update_display(cm, op.update.unwrap())
  }

  // Abort mouse wheel delta measurement, when scrolling explicitly
  if display.wheel_start_x is Some(_) &&
    (
      op.scroll_top is Some(_) ||
      op.scroll_left is Some(_) ||
      op.scroll_to_pos is Some(_)
    ) {
    display.wheel_start_x = None
  }

  // Propagate the scroll position to the actual DOM scroller
  match op.scroll_top {
    Some(t) => set_scroll_top(cm, t, op.force_scroll)
    None => ()
  }
  match op.scroll_left {
    Some(l) => set_scroll_left(cm, l, is_scroller=true, force_scroll=true)
    None => ()
  }
  // If we need to scroll a specific position into view, do so.
  match op.scroll_to_pos {
    Some(stp) => {
      let rect = scroll_pos_into_view(
        cm,
        clip_pos(doc, stp.from),
        clip_pos(doc, stp.to),
        stp.margin,
      )
      maybe_scroll_window(cm, rect)
    }
    None => ()
  }

  // Fire events for markers that are hidden/unidden by editing or undoing
  match op.maybe_hidden_markers {
    Some(hidden) =>
      for m in hidden {
        if m.lines.length() == 0 {
          m.emitter.signal("hide", [])
        }
      }
    None => ()
  }
  match op.maybe_unhidden_markers {
    Some(unhidden) =>
      for m in unhidden {
        if m.lines.length() > 0 {
          m.emitter.signal("unhide", [])
        }
      }
    None => ()
  }
  if display.wrapper.offset_height() != 0.0 {
    doc.set_scroll_top(cm.display.scroller.scroll_top())
  }

  // Fire change events, and delayed event handlers
  match op.change_objs {
    Some(objs) => cm.emitter.signal("changes", [Ed(cm), Changes(objs)])
    None => ()
  }
  match op.update {
    Some(u) => u.finish()
    None => ()
  }
}

///|
/// Run the given function in an operation.
pub fn[T] run_in_op(cm : Editor, f : () -> T) -> T {
  if cm.cur_op is Some(_) {
    return f()
  }
  start_operation(cm)
  let r : Ref[T?] = { val: None, }
  @js.try_finally(() => r.val = Some(f()), () => end_operation(cm))
  r.val.unwrap()
}

///|
/// Run the given function in an operation, for functions that may raise.
pub fn[T] run_in_op_raise(cm : Editor, f : () -> T raise) -> T raise {
  if cm.cur_op is Some(_) {
    return f()
  }
  start_operation(cm)
  let r = f() catch {
    e => {
      end_operation(cm)
      raise e
    }
  }
  end_operation(cm)
  r
}

///|
/// Wraps a function in an operation. Returns the wrapped function.
pub fn operation(cm : Editor, f : () -> Unit) -> () -> Unit {
  () => run_in_op(cm, f)
}
