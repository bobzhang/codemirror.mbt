// SCROLLING THINGS INTO VIEW

///|
/// If an editor sits on the top or bottom of the window, partially scrolled
/// out of view, this ensures that the cursor is visible.
fn maybe_scroll_window(cm : Editor, rect : Coords) -> Unit {
  if signal_dom_event_name(cm, "scrollCursorIntoView") {
    return
  }
  let display = cm.display
  let b = display.sizer.get_bounding_client_rect()
  let doc = display.wrapper.owner_document()
  let mut do_scroll : Bool? = None
  if rect.top + b.top() < 0.0 {
    do_scroll = Some(true)
  } else {
    let win_h = doc.default_view().inner_height()
    let h = if win_h != 0.0 {
      win_h
    } else {
      doc.document_element().unwrap().client_height()
    }
    if rect.bottom + b.top() > h {
      do_scroll = Some(false)
    }
  }
  match do_scroll {
    Some(ds) =>
      if !phantom {
        let scroll_node = elt(
          "div",
          text="\u{200b}",
          style="position: absolute; top: " +
            px(rect.top - display.view_offset - padding_top(cm.display)) +
            "; height: " +
            px(rect.bottom - rect.top + scroll_gap(cm) + display.bar_height) +
            "; left: " +
            px(rect.left) +
            "; width: " +
            px(dmax(2.0, rect.right - rect.left)) +
            ";",
        )
        ignore(cm.display.line_space.append_child(scroll_node))
        scroll_node.scroll_into_view(ds)
        ignore(cm.display.line_space.remove_child(scroll_node))
      }
    None => ()
  }
}

///|
/// Scroll a given position into view (immediately), verifying that it
/// actually became visible.
fn scroll_pos_into_view(
  cm : Editor,
  pos : Pos,
  end : Pos,
  margin : Double,
) -> Coords {
  let mut pos = pos
  let mut end = end
  if !cm.options.line_wrapping && physical_equal(pos, end) {
    // Set pos and end to the cursor positions around the character pos
    // sticks to.
    end = if pos.sticky == Some(Before) {
      Pos::new(pos.line, pos.ch + 1, sticky=Before)
    } else {
      pos
    }
    pos = if pos.ch != 0 {
      Pos::new(
        pos.line,
        if pos.sticky == Some(Before) {
          pos.ch - 1
        } else {
          pos.ch
        },
        sticky=After,
      )
    } else {
      pos
    }
  }
  let mut rect = Coords::new(0.0, 0.0, 0.0, 0.0)
  for _ in 0..<5 {
    let mut changed = false
    let coords = cursor_coords(cm, pos, "")
    let end_coords = if physical_equal(end, pos) {
      coords
    } else {
      cursor_coords(cm, end, "")
    }
    rect = Coords::new(
      dmin(coords.left, end_coords.left),
      dmax(coords.left, end_coords.left),
      dmin(coords.top, end_coords.top) - margin,
      dmax(coords.bottom, end_coords.bottom) + margin,
    )
    let (sl, st) = calculate_scroll_pos(cm, rect)
    let start_top = cm.doc.scroll_top
    let start_left = cm.doc.scroll_left
    match st {
      Some(st) => {
        update_scroll_top(cm, st)
        if dabs(cm.doc.scroll_top - start_top) > 1.0 {
          changed = true
        }
      }
      None => ()
    }
    match sl {
      Some(sl) => {
        set_scroll_left(cm, sl)
        if dabs(cm.doc.scroll_left - start_left) > 1.0 {
          changed = true
        }
      }
      None => ()
    }
    if !changed {
      break
    }
  }
  rect
}

///|
/// Scroll a given set of coordinates into view (immediately).
fn scroll_into_view_coords(cm : Editor, rect : Coords) -> Unit {
  let (sl, st) = calculate_scroll_pos(cm, rect)
  match st {
    Some(st) => update_scroll_top(cm, st)
    None => ()
  }
  match sl {
    Some(sl) => set_scroll_left(cm, sl)
    None => ()
  }
}

///|
/// Calculate a new scroll position needed to scroll the given rectangle
/// into view. Returns (scrollLeft, scrollTop); None means no change.
fn calculate_scroll_pos(cm : Editor, rect : Coords) -> (Double?, Double?) {
  let display = cm.display
  let snap_margin = text_height(cm.display)
  if rect.top < 0.0 {
    rect.top = 0.0
  }
  let screentop = match cm.cur_op {
    Some({ scroll_top: Some(t), .. }) => t
    _ => display.scroller.scroll_top()
  }
  let screen = display_height(cm)
  let mut result_top : Double? = None
  let mut result_left : Double? = None
  if rect.bottom - rect.top > screen {
    rect.bottom = rect.top + screen
  }
  let doc_bottom = cm.doc.height() + padding_vert(display)
  let at_top = rect.top < snap_margin
  let at_bottom = rect.bottom > doc_bottom - snap_margin
  if rect.top < screentop {
    result_top = Some(if at_top { 0.0 } else { rect.top })
  } else if rect.bottom > screentop + screen {
    let new_top = dmin(
      rect.top,
      (if at_bottom { doc_bottom } else { rect.bottom }) - screen,
    )
    if new_top != screentop {
      result_top = Some(new_top)
    }
  }
  let gutter_space = if cm.options.fixed_gutter {
    0.0
  } else {
    display.gutters.offset_width()
  }
  let screenleft = match cm.cur_op {
    Some({ scroll_left: Some(l), .. }) => l
    _ => display.scroller.scroll_left() - gutter_space
  }
  let screenw = display_width(cm) - display.gutters.offset_width()
  let too_wide = rect.right - rect.left > screenw
  if too_wide {
    rect.right = rect.left + screenw
  }
  if rect.left < 10.0 {
    result_left = Some(0.0)
  } else if rect.left < screenleft {
    result_left = Some(
      dmax(0.0, rect.left + gutter_space - (if too_wide { 0.0 } else { 10.0 })),
    )
  } else if rect.right > screenw + screenleft - 3.0 {
    result_left = Some(
      rect.right + (if too_wide { 0.0 } else { 10.0 }) - screenw,
    )
  }
  (result_left, result_top)
}

///|
/// Store a relative adjustment to the scroll position in the current
/// operation (to be applied when the operation finishes).
fn add_to_scroll_top(cm : Editor, top : Double) -> Unit {
  resolve_scroll_to_pos(cm)
  let op = cm.cur_op.unwrap()
  op.scroll_top = Some(
    (match op.scroll_top {
      None => cm.doc.scroll_top
      Some(t) => t
    }) +
    top,
  )
}

///|
/// Make sure that at the end of the operation the current cursor is shown.
fn ensure_cursor_visible(cm : Editor) -> Unit {
  resolve_scroll_to_pos(cm)
  let cur = cm.doc.get_cursor()
  cm.cur_op.unwrap().scroll_to_pos = Some({
    from: cur,
    to: cur,
    margin: cm.options.cursor_scroll_margin,
  })
}

///|
fn scroll_to_coords(cm : Editor, x : Double?, y : Double?) -> Unit {
  if x is Some(_) || y is Some(_) {
    resolve_scroll_to_pos(cm)
  }
  let op = cm.cur_op.unwrap()
  if x is Some(_) {
    op.scroll_left = x
  }
  if y is Some(_) {
    op.scroll_top = y
  }
}

///|
fn scroll_to_range(cm : Editor, range : ScrollToPos) -> Unit {
  resolve_scroll_to_pos(cm)
  cm.cur_op.unwrap().scroll_to_pos = Some(range)
}

///|
/// When an operation has its scrollToPos property set, and another scroll
/// action is applied before the end of the operation, this 'simulates'
/// scrolling that position into view in a cheap way.
fn resolve_scroll_to_pos(cm : Editor) -> Unit {
  let op = cm.cur_op.unwrap()
  match op.scroll_to_pos {
    Some(range) => {
      op.scroll_to_pos = None
      let from = estimate_coords(cm, range.from)
      let to = estimate_coords(cm, range.to)
      scroll_to_coords_range(cm, from, to, range.margin)
    }
    None => ()
  }
}

///|
fn scroll_to_coords_range(
  cm : Editor,
  from : Coords,
  to : Coords,
  margin : Double,
) -> Unit {
  let (sl, st) = calculate_scroll_pos(
    cm,
    Coords::new(
      dmin(from.left, to.left),
      dmax(from.right, to.right),
      dmin(from.top, to.top) - margin,
      dmax(from.bottom, to.bottom) + margin,
    ),
  )
  scroll_to_coords(cm, sl, st)
}

///|
/// Sync the scrollable area and scrollbars, ensure the viewport covers the
/// visible area.
fn update_scroll_top(cm : Editor, val : Double) -> Unit {
  if dabs(cm.doc.scroll_top - val) < 2.0 {
    return
  }
  if !gecko {
    update_display_simple(
      cm,
      Some({ top: Some(val), bottom: None, ensure: None, }),
    )
  }
  set_scroll_top(cm, val, true)
  if gecko {
    update_display_simple(cm, None)
  }
  start_worker(cm, 100)
}

///|
fn set_scroll_top(cm : Editor, val : Double, force_scroll : Bool) -> Unit {
  let val = dmax(
    0.0,
    dmin(
      cm.display.scroller.scroll_height() - cm.display.scroller.client_height(),
      val,
    ),
  )
  if cm.display.scroller.scroll_top() == val && !force_scroll {
    return
  }
  cm.doc.set_scroll_top(val)
  match cm.display.scrollbars {
    Some(s) => s.set_scroll_top(val)
    None => ()
  }
  if cm.display.scroller.scroll_top() != val {
    cm.display.scroller.set_scroll_top(val)
  }
}

///|
/// Sync scroller and scrollbar, ensure the gutter elements are aligned.
fn set_scroll_left(
  cm : Editor,
  val : Double,
  is_scroller~ : Bool = false,
  force_scroll~ : Bool = false,
) -> Unit {
  let val = dmax(
    0.0,
    dmin(
      val,
      cm.display.scroller.scroll_width() - cm.display.scroller.client_width(),
    ),
  )
  if (if is_scroller {
      val == cm.doc.scroll_left
    } else {
      dabs(cm.doc.scroll_left - val) < 2.0
    }) &&
    !force_scroll {
    return
  }
  cm.doc.set_scroll_left(val)
  align_horizontally(cm)
  if cm.display.scroller.scroll_left() != val {
    cm.display.scroller.set_scroll_left(val)
  }
  match cm.display.scrollbars {
    Some(s) => s.set_scroll_left(val)
    None => ()
  }
}
