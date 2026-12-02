// Reading line heights from the DOM.

///|
/// Read the actual heights of the rendered lines, and update their stored
/// heights to match.
fn update_heights_in_viewport(cm : Editor) -> Unit {
  let display = cm.display
  let view_top = dmax(0.0, display.scroller.get_bounding_client_rect().top())
  let mut old_height = display.line_div.get_bounding_client_rect().top()
  let mut must_scroll = 0.0
  for cur in display.view {
    let wrapping = cm.options.line_wrapping
    let mut width = 0.0
    if cur.hidden {
      continue
    }
    old_height += cur.line.height
    let b = cur.node.unwrap().get_bounding_client_rect()
    let height = b.bottom() - b.top()
    // Check that lines don't extend past the right of the current editor
    // width
    if !wrapping {
      match cur.text.unwrap().first_child() {
        Some(fc) =>
          width = fc.get_bounding_client_rect().right() - b.left() - 1.0
        None => ()
      }
    }
    let diff = cur.line.height - height
    if diff > 0.005 || diff < -0.005 {
      if old_height < view_top {
        must_scroll -= diff
      }
      update_line_height(cur.line, height)
      update_widget_height(cur.line)
      match cur.rest {
        Some(rest) =>
          for l in rest {
            update_widget_height(l)
          }
        None => ()
      }
    }
    if width > cm.display.sizer_width.unwrap_or(0.0) {
      let ch_width = math_ceil(width / char_width(cm.display)).to_int()
      if ch_width > cm.display.max_line_length {
        cm.display.max_line_length = ch_width
        cm.display.max_line = Some(cur.line)
        cm.display.max_line_changed = true
      }
    }
  }
  if dabs(must_scroll) > 2.0 {
    display.scroller.set_scroll_top(display.scroller.scroll_top() + must_scroll)
  }
}

///|
/// Read and store the height of line widgets associated with the given
/// line.
fn update_widget_height(line : Line) -> Unit {
  match line.widgets {
    Some(ws) =>
      for w in ws {
        match w.node.node().parent_node() {
          Some(p) => w.set_height(Some(p.offset_height()))
          None => ()
        }
      }
    None => ()
  }
}

///|
/// Compute the lines that are visible in a given viewport (defaults the
/// current scroll position).
fn visible_lines(
  display : Display,
  doc : Doc,
  viewport : Viewport?,
) -> VisibleLines {
  let top = match viewport {
    Some({ top: Some(t), .. }) => dmax(0.0, t)
    _ => display.scroller.scroll_top()
  }
  let top = math_floor(top - padding_top(display))
  let bottom = match viewport {
    Some({ bottom: Some(b), .. }) => b
    _ => top + display.wrapper.client_height()
  }
  let mut from = line_at_height(doc, top)
  let mut to = line_at_height(doc, bottom)
  // Ensure is a {from, to} object, and forces those lines into the viewport
  // (if possible).
  match viewport {
    Some({ ensure: Some(ensure), .. }) => {
      let ensure_from = ensure.from.line
      let ensure_to = ensure.to.line
      if ensure_from < from {
        from = ensure_from
        to = line_at_height(
          doc,
          height_at_line(get_line(doc, ensure_from)) +
          display.wrapper.client_height(),
        )
      } else if imin(ensure_to, doc.last_line()) >= to {
        from = line_at_height(
          doc,
          height_at_line(get_line(doc, ensure_to)) -
          display.wrapper.client_height(),
        )
        to = ensure_to
      }
    }
    _ => ()
  }
  { from, to: imax(to, from + 1), }
}
