// DISPLAY DRAWING

///|
fn DisplayUpdate::new(
  cm : Editor,
  viewport : Viewport?,
  force : Bool,
) -> DisplayUpdate {
  let display = cm.display
  {
    viewport,
    visible: visible_lines(display, cm.doc, viewport),
    editor_is_hidden: display.wrapper.offset_width() == 0.0,
    wrapper_height: display.wrapper.client_height(),
    wrapper_width: display.wrapper.client_width(),
    old_display_width: display_width(cm),
    force,
    dims: get_dimensions(cm),
    events: [],
  }
}

///|
fn DisplayUpdate::signal(
  self : DisplayUpdate,
  emitter : Emitter[EvArg],
  ty : String,
  args : Array[EvArg],
) -> Unit {
  if emitter.has_handler(ty) {
    self.events.push((emitter, ty, args))
  }
}

///|
fn DisplayUpdate::finish(self : DisplayUpdate) -> Unit {
  for e in self.events {
    e.0.signal(e.1, e.2)
  }
}

///|
fn maybe_clip_scrollbars(cm : Editor) -> Unit {
  let display = cm.display
  if !display.scrollbars_clipped && display.scroller.offset_width() != 0.0 {
    display.native_bar_width = display.scroller.offset_width() -
      display.scroller.client_width()
    display.height_forcer.set_style("height", px(scroll_gap(cm)))
    display.sizer.set_style("marginBottom", px(-display.native_bar_width))
    display.sizer.set_style("borderRightWidth", px(scroll_gap(cm)))
    display.scrollbars_clipped = true
  }
}

///|
priv struct SelectionSnapshot {
  active_elt : @js.Node
  anchor_node : @js.Node?
  anchor_offset : Int32
  focus_node : @js.Node?
  focus_offset : Int32
}

///|
fn selection_snapshot(cm : Editor) -> SelectionSnapshot? {
  if cm.has_focus() {
    return None
  }
  guard active_elt(cm.root()) is Some(active) else { return None }
  if !contains(cm.display.line_div, active) {
    return None
  }
  let sel = cm.win().get_selection()
  match sel.anchor_node() {
    Some(an) =>
      if sel.has_extend() && contains(cm.display.line_div, an) {
        return Some({
          active_elt: active,
          anchor_node: Some(an),
          anchor_offset: sel.anchor_offset(),
          focus_node: sel.focus_node(),
          focus_offset: sel.focus_offset(),
        })
      }
    None => ()
  }
  Some({
    active_elt: active,
    anchor_node: None,
    anchor_offset: 0,
    focus_node: None,
    focus_offset: 0,
  })
}

///|
let input_name_re : @js.RegExp = @js.RegExp::new("^(INPUT|TEXTAREA)$")

///|
fn restore_selection(snapshot : SelectionSnapshot?) -> Unit {
  guard snapshot is Some(snapshot) else { return }
  match active_elt(snapshot.active_elt.root_node()) {
    Some(a) => if a == snapshot.active_elt { return }
    None => ()
  }
  snapshot.active_elt.focus()
  if !input_name_re.matches(snapshot.active_elt.node_name()) {
    match (snapshot.anchor_node, snapshot.focus_node) {
      (Some(an), Some(fnode)) => {
        let body = @js.document().body().unwrap()
        if contains(body, an) && contains(body, fnode) {
          let doc = snapshot.active_elt.owner_document()
          let sel = doc.default_view().get_selection()
          let range = @js.range_on(
            an,
            snapshot.anchor_offset,
            snapshot.anchor_offset,
            an,
          )
          range.collapse(false)
          sel.remove_all_ranges()
          sel.add_range(range)
          sel.extend_to(fnode, snapshot.focus_offset)
        }
      }
      _ => ()
    }
  }
}

///|
/// Does the actual updating of the line display. Bails out (returning
/// false) when there is nothing to be done and forced is false.
fn update_display_if_needed(cm : Editor, update : DisplayUpdate) -> Bool {
  let display = cm.display
  let doc = cm.doc
  if update.editor_is_hidden {
    reset_view(cm)
    return false
  }
  let same_view = match display.rendered_view {
    Some(rv) => physical_equal(rv, display.view)
    None => false
  }
  let line_numbers_ok = match display.update_line_numbers {
    None => true
    Some(u) => u >= display.view_to
  }
  // Bail out if the visible area is already rendered and nothing changed.
  if !update.force &&
    update.visible.from >= display.view_from &&
    update.visible.to <= display.view_to &&
    line_numbers_ok &&
    same_view &&
    count_dirty_view(cm) == 0 {
    return false
  }
  if maybe_update_line_number_width(cm) {
    reset_view(cm)
    update.dims = get_dimensions(cm)
  }

  // Compute a suitable new viewport (from & to)
  let end = doc.first + doc.size()
  let mut from = imax(
    update.visible.from - cm.options.viewport_margin,
    doc.first,
  )
  let mut to = imin(end, update.visible.to + cm.options.viewport_margin)
  if display.view_from < from && from - display.view_from < 20 {
    from = imax(doc.first, display.view_from)
  }
  if display.view_to > to && display.view_to - to < 20 {
    to = imin(end, display.view_to)
  }
  if saw_collapsed_spans.val {
    from = visual_line_no(cm.doc, from)
    to = visual_line_end_no(cm.doc, to)
  }
  let different = from != display.view_from ||
    to != display.view_to ||
    display.last_wrap_height != update.wrapper_height ||
    display.last_wrap_width != update.wrapper_width
  adjust_view(cm, from, to)
  display.view_offset = height_at_line(get_line(cm.doc, display.view_from))
  // Position the mover div to align with the current scroll position
  cm.display.mover.set_style("top", px(display.view_offset))
  let to_update = count_dirty_view(cm)
  let same_view = match display.rendered_view {
    Some(rv) => physical_equal(rv, display.view)
    None => false
  }
  let line_numbers_ok = match display.update_line_numbers {
    None => true
    Some(u) => u >= display.view_to
  }
  if !different &&
    to_update == 0 &&
    !update.force &&
    same_view &&
    line_numbers_ok {
    return false
  }

  // For big changes, we hide the enclosing element during the update, since
  // that speeds up the operations on most browsers.
  let sel_snapshot = selection_snapshot(cm)
  if to_update > 4 {
    display.line_div.set_style("display", "none")
  }
  patch_display(cm, display.update_line_numbers, update.dims)
  if to_update > 4 {
    display.line_div.set_style("display", "")
  }
  display.rendered_view = Some(display.view)
  // There might have been a widget with a focused element that got hidden
  // or updated, if so re-focus it.
  restore_selection(sel_snapshot)

  // Prevent selection and cursors from interfering with the scroll width
  // and height.
  ignore(remove_children(display.cursor_div))
  ignore(remove_children(display.selection_div))
  display.gutters.set_style("height", "0")
  display.sizer.set_style("minHeight", "0")
  if different {
    display.last_wrap_height = update.wrapper_height
    display.last_wrap_width = update.wrapper_width
    start_worker(cm, 400)
  }
  display.update_line_numbers = None
  true
}

///|
fn post_update_display(cm : Editor, update : DisplayUpdate) -> Unit {
  let mut viewport = update.viewport
  let mut first = true
  while true {
    if !first ||
      !cm.options.line_wrapping ||
      update.old_display_width == display_width(cm) {
      // Clip forced viewport to actual scrollable area.
      match viewport {
        Some({ top: Some(t), .. }) =>
          viewport = Some({
            top: Some(
              dmin(
                cm.doc.height() + padding_vert(cm.display) - display_height(cm),
                t,
              ),
            ),
            bottom: None,
            ensure: None,
          })
        _ => ()
      }
      // Updated line heights might result in the drawn area not actually
      // covering the viewport. Keep looping until it does.
      update.visible = visible_lines(cm.display, cm.doc, viewport)
      if update.visible.from >= cm.display.view_from &&
        update.visible.to <= cm.display.view_to {
        break
      }
    } else if first {
      update.visible = visible_lines(cm.display, cm.doc, viewport)
    }
    if !update_display_if_needed(cm, update) {
      break
    }
    update_heights_in_viewport(cm)
    let bar_measure = measure_for_scrollbars(cm)
    update_selection(cm)
    update_scrollbars(cm, Some(bar_measure))
    set_document_height(cm, bar_measure)
    update.force = false
    first = false
  }
  update.signal(cm.emitter, "update", [Ed(cm)])
  if cm.display.view_from != cm.display.reported_view_from ||
    cm.display.view_to != cm.display.reported_view_to {
    update.signal(cm.emitter, "viewportChange", [
      Ed(cm),
      IntArg(cm.display.view_from),
      IntArg(cm.display.view_to),
    ])
    cm.display.reported_view_from = cm.display.view_from
    cm.display.reported_view_to = cm.display.view_to
  }
}

///|
fn update_display_simple(cm : Editor, viewport : Viewport?) -> Unit {
  let update = DisplayUpdate::new(cm, viewport, false)
  if update_display_if_needed(cm, update) {
    update_heights_in_viewport(cm)
    post_update_display(cm, update)
    let bar_measure = measure_for_scrollbars(cm)
    update_selection(cm)
    update_scrollbars(cm, Some(bar_measure))
    set_document_height(cm, bar_measure)
    update.finish()
  }
}

///|
/// Sync the actual display DOM structure with display.view, removing nodes
/// for lines that are no longer in view, and creating the ones that are not
/// there yet, and updating the ones that are out of date.
fn patch_display(
  cm : Editor,
  update_numbers_from : Int32?,
  dims : Dimensions,
) -> Unit {
  let display = cm.display
  let line_numbers = cm.options.line_numbers
  let container = display.line_div
  let mut cur = container.first_child()
  let rm = (node : @js.Node) => {
    let next = node.next_sibling()
    // Works around a throw-scroll bug in OS X Webkit
    if webkit &&
      mac &&
      (match cm.display.current_wheel_target {
        Some(t) => t == node
        None => false
      }) {
      node.set_style("display", "none")
    } else {
      match node.parent_node() {
        Some(p) => ignore(p.remove_child(node))
        None => ()
      }
    }
    next
  }
  let view = display.view
  let mut line_n = display.view_from
  // Loop over the elements in the view, syncing cur (the DOM nodes in
  // display.lineDiv) with the view as we go.
  for line_view in view {
    if line_view.hidden {
      ()
    } else if line_view.node is None ||
      !(match line_view.node.unwrap().parent_node() {
        Some(p) => p == container
        None => false
      }) {
      // Not drawn yet
      let node = build_line_element(cm, line_view, line_n, dims)
      match cur {
        Some(c) => ignore(container.insert_before(node, c))
        None => ignore(container.append_child(node))
      }
    } else {
      // Already drawn
      let lv_node = line_view.node.unwrap()
      while cur is Some(c) && !(c == lv_node) {
        cur = rm(c)
      }
      let mut update_number = line_numbers &&
        (match update_numbers_from {
          Some(u) => u <= line_n
          None => false
        }) &&
        line_view.line_number is Some(_)
      match line_view.changes {
        Some(changes) => {
          if changes.contains("gutter") {
            update_number = false
          }
          update_line_for_changes(cm, line_view, line_n, dims)
        }
        None => ()
      }
      if update_number {
        let ln = line_view.line_number.unwrap()
        ignore(remove_children(ln))
        ignore(ln.append_child(text_node(line_number_for(cm.options, line_n))))
      }
      cur = line_view.node.unwrap().next_sibling()
    }
    line_n += line_view.size
  }
  while cur is Some(c) {
    cur = rm(c)
  }
}

///|
fn update_gutter_space(display : Display) -> Unit {
  let width = display.gutters.offset_width()
  display.sizer.set_style("marginLeft", px(width))
  // Send an event to consumers responding to changes in gutter width.
  signal_later(display.emitter, "gutterChanged", [])
}

///|
fn set_document_height(cm : Editor, measure : ScrollMeasure) -> Unit {
  cm.display.sizer.set_style("minHeight", px(measure.doc_height))
  cm.display.height_forcer.set_style("top", px(measure.doc_height))
  cm.display.gutters.set_style(
    "height",
    px(measure.doc_height + cm.display.bar_height + scroll_gap(cm)),
  )
}
