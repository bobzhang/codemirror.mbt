// When an aspect of a line changes, a string is added to lineView.changes.
// This updates the relevant part of the line's DOM structure.

///|
fn update_line_for_changes(
  cm : Editor,
  line_view : LineView,
  line_n : Int32,
  dims : Dimensions,
) -> Unit {
  match line_view.changes {
    Some(changes) =>
      for ty in changes {
        match ty {
          "text" => update_line_text(cm, line_view)
          "gutter" => update_line_gutter(cm, line_view, line_n, dims)
          "class" => update_line_classes(cm, line_view)
          "widget" => update_line_widgets(cm, line_view, dims)
          _ => ()
        }
      }
    None => ()
  }
  line_view.changes = None
}

///|
/// Lines with gutter elements, widgets or a background class need to be
/// wrapped, and have the extra elements added to the wrapper div.
fn ensure_line_wrapped(line_view : LineView) -> @js.Node {
  let text = line_view.text.unwrap()
  match line_view.node {
    Some(node) if !(node == text) => node
    _ => {
      let node = elt("div", style="position: relative")
      match text.parent_node() {
        Some(p) => ignore(p.replace_child(node, text))
        None => ()
      }
      ignore(node.append_child(text))
      line_view.node = Some(node)
      node
    }
  }
}

///|
fn update_line_background(cm : Editor, line_view : LineView) -> Unit {
  let mut cls = match line_view.bg_class {
    Some(b) => Some(b + " " + line_view.line.bg_class.unwrap_or(""))
    None => line_view.line.bg_class
  }
  match cls {
    Some(c) => cls = Some(c + " CodeMirror-linebackground")
    None => ()
  }
  match line_view.background {
    Some(bg) =>
      match cls {
        Some(c) => bg.set_class_name(c)
        None => {
          match bg.parent_node() {
            Some(p) => ignore(p.remove_child(bg))
            None => ()
          }
          line_view.background = None
        }
      }
    None =>
      match cls {
        Some(c) => {
          let wrap = ensure_line_wrapped(line_view)
          let bg = elt("div", class_name=c)
          match wrap.first_child() {
            Some(fc) => ignore(wrap.insert_before(bg, fc))
            None => ignore(wrap.append_child(bg))
          }
          line_view.background = Some(bg)
          cm.display.input.set_uneditable(bg)
        }
        None => ()
      }
  }
}

///|
/// Wrapper around build_line_content which will reuse the structure in
/// display.externalMeasured when possible.
fn get_line_content(cm : Editor, line_view : LineView) -> LineBuilder {
  match cm.display.external_measured {
    Some(ext) =>
      if physical_equal(ext.line, line_view.line) && ext.built is Some(built) {
        cm.display.external_measured = None
        line_view.measure = ext.measure
        return built
      }
    None => ()
  }
  build_line_content(cm, line_view)
}

///|
/// Redraw the line's text.
fn update_line_text(cm : Editor, line_view : LineView) -> Unit {
  let text = line_view.text.unwrap()
  let cls = text.class_name()
  let built = get_line_content(cm, line_view)
  match line_view.node {
    Some(n) => if n == text { line_view.node = Some(built.pre) }
    None => ()
  }
  match text.parent_node() {
    Some(p) => ignore(p.replace_child(built.pre, text))
    None => ()
  }
  line_view.text = Some(built.pre)
  if built.bg_class != line_view.bg_class ||
    built.text_class != line_view.text_class {
    line_view.bg_class = built.bg_class
    line_view.text_class = built.text_class
    update_line_classes(cm, line_view)
  } else if cls != "" {
    built.pre.set_class_name(cls)
  }
}

///|
fn update_line_classes(cm : Editor, line_view : LineView) -> Unit {
  update_line_background(cm, line_view)
  match line_view.line.wrap_class {
    Some(wc) => ensure_line_wrapped(line_view).set_class_name(wc)
    None =>
      match (line_view.node, line_view.text) {
        (Some(n), Some(t)) => if !(n == t) { n.set_class_name("") }
        _ => ()
      }
  }
  let text_class = match line_view.text_class {
    Some(tc) => Some(tc + " " + line_view.line.text_class.unwrap_or(""))
    None => line_view.line.text_class
  }
  line_view.text.unwrap().set_class_name(text_class.unwrap_or(""))
}

///|
fn update_line_gutter(
  cm : Editor,
  line_view : LineView,
  line_n : Int32,
  dims : Dimensions,
) -> Unit {
  match line_view.gutter {
    Some(g) => {
      ignore(line_view.node.unwrap().remove_child(g))
      line_view.gutter = None
    }
    None => ()
  }
  match line_view.gutter_background {
    Some(g) => {
      ignore(line_view.node.unwrap().remove_child(g))
      line_view.gutter_background = None
    }
    None => ()
  }
  let left_px = if cm.options.fixed_gutter {
    dims.fixed_pos
  } else {
    -dims.gutter_total_width
  }
  match line_view.line.gutter_class {
    Some(gc) => {
      let wrap = ensure_line_wrapped(line_view)
      let gb = elt(
        "div",
        class_name="CodeMirror-gutter-background " + gc,
        style="left: " + px(left_px) + "; width: " + px(dims.gutter_total_width),
      )
      line_view.gutter_background = Some(gb)
      cm.display.input.set_uneditable(gb)
      ignore(wrap.insert_before(gb, line_view.text.unwrap()))
    }
    None => ()
  }
  let markers = line_view.line.gutter_markers
  if cm.options.line_numbers || markers is Some(_) {
    let wrap = ensure_line_wrapped(line_view)
    let gutter_wrap = elt(
      "div",
      class_name="CodeMirror-gutter-wrapper",
      style="left: " + px(left_px),
    )
    line_view.gutter = Some(gutter_wrap)
    gutter_wrap.set_attribute("aria-hidden", "true")
    cm.display.input.set_uneditable(gutter_wrap)
    ignore(wrap.insert_before(gutter_wrap, line_view.text.unwrap()))
    match line_view.line.gutter_class {
      Some(gc) =>
        gutter_wrap.set_class_name(gutter_wrap.class_name() + " " + gc)
      None => ()
    }
    if cm.options.line_numbers &&
      (match markers {
        None => true
        Some(m) => !m.contains("CodeMirror-linenumbers")
      }) {
      line_view.line_number = Some(
        gutter_wrap.append_child(
          elt(
            "div",
            text=line_number_for(cm.options, line_n),
            class_name="CodeMirror-linenumber CodeMirror-gutter-elt",
            style="left: " +
              px(dims.gutter_left.get("CodeMirror-linenumbers").unwrap_or(0.0)) +
              "; width: " +
              px(cm.display.line_num_inner_width),
          ),
        ),
      )
    }
    match markers {
      Some(markers) =>
        for spec in cm.display.gutter_specs {
          let id = spec.class_name
          match markers.get(id) {
            Some(found) =>
              ignore(
                gutter_wrap.append_child(
                  elt(
                    "div",
                    children=[found.node()],
                    class_name="CodeMirror-gutter-elt",
                    style="left: " +
                      px(dims.gutter_left.get(id).unwrap_or(0.0)) +
                      "; width: " +
                      px(dims.gutter_width.get(id).unwrap_or(0.0)),
                  ),
                ),
              )
            None => ()
          }
        }
      None => ()
    }
  }
}

///|
fn update_line_widgets(
  cm : Editor,
  line_view : LineView,
  dims : Dimensions,
) -> Unit {
  if line_view.alignable is Some(_) {
    line_view.alignable = None
  }
  let is_widget = class_test("CodeMirror-linewidget")
  let node = line_view.node.unwrap()
  let mut cur = node.first_child()
  while cur is Some(n) {
    let next = n.next_sibling()
    if is_widget.matches(n.class_name()) {
      ignore(node.remove_child(n))
    }
    cur = next
  }
  insert_line_widgets(cm, line_view, dims)
}

///|
/// Build a line's DOM representation from scratch.
fn build_line_element(
  cm : Editor,
  line_view : LineView,
  line_n : Int32,
  dims : Dimensions,
) -> @js.Node {
  let built = get_line_content(cm, line_view)
  line_view.text = Some(built.pre)
  line_view.node = Some(built.pre)
  if built.bg_class is Some(_) {
    line_view.bg_class = built.bg_class
  }
  if built.text_class is Some(_) {
    line_view.text_class = built.text_class
  }
  update_line_classes(cm, line_view)
  update_line_gutter(cm, line_view, line_n, dims)
  insert_line_widgets(cm, line_view, dims)
  line_view.node.unwrap()
}

///|
/// A lineView may contain multiple logical lines (when merged by collapsed
/// spans). The widgets for all of them need to be drawn.
fn insert_line_widgets(
  cm : Editor,
  line_view : LineView,
  dims : Dimensions,
) -> Unit {
  insert_line_widgets_for(cm, line_view.line, line_view, dims, true)
  match line_view.rest {
    Some(rest) =>
      for l in rest {
        insert_line_widgets_for(cm, l, line_view, dims, false)
      }
    None => ()
  }
}

///|
fn insert_line_widgets_for(
  cm : Editor,
  line : Line,
  line_view : LineView,
  dims : Dimensions,
  allow_above : Bool,
) -> Unit {
  guard line.widgets is Some(ws) else { return }
  let wrap = ensure_line_wrapped(line_view)
  for widget in ws {
    let node = elt(
      "div",
      children=[widget.node.node()],
      class_name="CodeMirror-linewidget" +
        (match widget.class_name {
          Some(c) => " " + c
          None => ""
        }),
    )
    if !widget.handle_mouse_events {
      node.set_attribute("cm-ignore-events", "true")
    }
    position_line_widget(widget, node, line_view, dims)
    cm.display.input.set_uneditable(node)
    if allow_above && widget.above {
      ignore(
        wrap.insert_before(
          node,
          match line_view.gutter {
            Some(g) => g
            None => line_view.text.unwrap()
          },
        ),
      )
    } else {
      ignore(wrap.append_child(node))
    }
    signal_later(widget.emitter, "redraw", [])
  }
}

///|
fn position_line_widget(
  widget : LineWidget,
  node : @js.Node,
  line_view : LineView,
  dims : Dimensions,
) -> Unit {
  if widget.no_h_scroll {
    match line_view.alignable {
      Some(a) => a.push(node)
      None => line_view.alignable = Some([node])
    }
    let mut width = dims.wrapper_width
    node.set_style("left", px(dims.fixed_pos))
    if !widget.cover_gutter {
      width -= dims.gutter_total_width
      node.set_style("paddingLeft", px(dims.gutter_total_width))
    }
    node.set_style("width", px(width))
  }
  if widget.cover_gutter {
    node.set_style("zIndex", "5")
    node.set_style("position", "relative")
    if !widget.no_h_scroll {
      node.set_style("marginLeft", px(-dims.gutter_total_width))
    }
  }
}
