// Gutters and line numbers.

///|
fn get_gutters(
  gutters : Array[GutterSpec],
  line_numbers : Bool,
) -> Array[GutterSpec] {
  let result = []
  let mut saw_line_numbers = false
  for g in gutters {
    if g.class_name == "CodeMirror-linenumbers" {
      if !line_numbers {
        continue
      } else {
        saw_line_numbers = true
      }
    }
    result.push(g)
  }
  if line_numbers && !saw_line_numbers {
    result.push({ class_name: "CodeMirror-linenumbers", style: None, })
  }
  result
}

///|
/// Rebuild the gutter elements, ensure the margin to the left of the code
/// matches their width.
fn render_gutters(display : Display) -> Unit {
  let gutters = display.gutters
  let specs = display.gutter_specs
  ignore(remove_children(gutters))
  display.line_gutter = None
  for spec in specs {
    let g_elt = gutters.append_child(
      elt("div", class_name="CodeMirror-gutter " + spec.class_name),
    )
    match spec.style {
      Some(s) => g_elt.set_css_text(s)
      None => ()
    }
    if spec.class_name == "CodeMirror-linenumbers" {
      display.line_gutter = Some(g_elt)
      g_elt.set_style(
        "width",
        px(
          if display.line_num_width != 0.0 {
            display.line_num_width
          } else {
            1.0
          },
        ),
      )
    }
  }
  gutters.set_style("display", if specs.length() > 0 { "" } else { "none" })
  update_gutter_space(display)
}

///|
fn update_gutters(cm : Editor) -> Unit {
  render_gutters(cm.display)
  reg_change(cm)
  align_horizontally(cm)
}

///|
/// Re-align line numbers and gutter marks to compensate for horizontal
/// scrolling.
fn align_horizontally(cm : Editor) -> Unit {
  let display = cm.display
  let view = display.view
  if !display.align_widgets &&
    (display.gutters.first_child() is None || !cm.options.fixed_gutter) {
    return
  }
  let comp = compensate_for_h_scroll(display) -
    display.scroller.scroll_left() +
    cm.doc.scroll_left
  let gutter_w = display.gutters.offset_width()
  let left = px(comp)
  for v in view {
    if v.hidden {
      continue
    }
    if cm.options.fixed_gutter {
      match v.gutter {
        Some(g) => g.set_style("left", left)
        None => ()
      }
      match v.gutter_background {
        Some(g) => g.set_style("left", left)
        None => ()
      }
    }
    match v.alignable {
      Some(align) =>
        for a in align {
          a.set_style("left", left)
        }
      None => ()
    }
  }
  if cm.options.fixed_gutter {
    display.gutters.set_style("left", px(comp + gutter_w))
  }
}

///|
/// Ensure that the line number gutter is still the right size for the
/// current document size. Returns true when an update is needed.
fn maybe_update_line_number_width(cm : Editor) -> Bool {
  if !cm.options.line_numbers {
    return false
  }
  let doc = cm.doc
  let last = line_number_for(cm.options, doc.first + doc.size() - 1)
  let display = cm.display
  if Some(last.length()) != display.line_num_chars {
    let probe = display.measure.append_child(
      elt(
        "div",
        children=[elt("div", text=last)],
        class_name="CodeMirror-linenumber CodeMirror-gutter-elt",
      ),
    )
    let inner_w = probe.first_child().unwrap().offset_width()
    let padding = probe.offset_width() - inner_w
    match display.line_gutter {
      Some(lg) => {
        lg.set_style("width", "")
        display.line_num_inner_width = dmax(
            inner_w,
            lg.offset_width() - padding,
          ) +
          1.0
        display.line_num_width = display.line_num_inner_width + padding
        display.line_num_chars = Some(
          if display.line_num_inner_width != 0.0 {
            last.length()
          } else {
            -1
          },
        )
        lg.set_style("width", px(display.line_num_width))
      }
      None => ()
    }
    update_gutter_space(cm.display)
    return true
  }
  false
}
