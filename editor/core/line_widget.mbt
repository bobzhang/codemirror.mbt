// Line widgets are block elements displayed above or below a line.

///|
pub fn LineWidget::clear(self : LineWidget) -> Unit {
  guard self.line is Some(line) else { return }
  let cm = self.doc.cm
  guard line_no(line) is Some(no) else { return }
  guard line.widgets is Some(ws) else { return }
  let i = index_of_phys(ws, self)
  if i >= 0 {
    ws.remove(i) |> ignore
  }
  if ws.length() == 0 {
    line.widgets = None
  }
  let height = widget_height(self)
  update_line_height(line, dmax(0.0, line.height - height))
  match cm {
    Some(cm) => {
      run_in_op(cm, () => {
        adjust_scroll_when_above_visible(cm, line, -height)
        reg_line_change(cm, no, "widget")
      })
      signal_later(cm.emitter, "lineWidgetCleared", [
        Ed(cm),
        Widget(self),
        IntArg(no),
      ])
    }
    None => ()
  }
}

///|
pub fn LineWidget::changed(self : LineWidget) -> Unit {
  let old_h = self.height.unwrap_or(0.0)
  let cm = self.doc.cm
  guard self.line is Some(line) else { return }
  self.height = None
  let diff = widget_height(self) - old_h
  if diff == 0.0 {
    return
  }
  if !line_is_hidden(self.doc, line) {
    update_line_height(line, line.height + diff)
  }
  match cm {
    Some(cm) =>
      run_in_op(cm, () => {
        cm.cur_op.unwrap().force_update = true
        adjust_scroll_when_above_visible(cm, line, diff)
        signal_later(cm.emitter, "lineWidgetChanged", [
          Ed(cm),
          Widget(self),
          IntArg(line_no_(line)),
        ])
      })
    None => ()
  }
}

///|
pub fn LineWidget::node(self : LineWidget) -> ViewNode {
  self.node
}

///|
pub fn LineWidget::line(self : LineWidget) -> Line? {
  self.line
}

///|
fn adjust_scroll_when_above_visible(
  cm : Editor,
  line : Line,
  diff : Double,
) -> Unit {
  let top = match cm.cur_op {
    Some(op) =>
      match op.scroll_top {
        Some(t) => t
        None => cm.doc.scroll_top
      }
    None => cm.doc.scroll_top
  }
  if height_at_line(line) < top {
    add_to_scroll_top(cm, diff)
  }
}

///|
fn add_line_widget(
  doc : Doc,
  handle : LineRef,
  node : ViewNode,
  cover_gutter~ : Bool = false,
  no_h_scroll~ : Bool = false,
  above~ : Bool = false,
  handle_mouse_events~ : Bool = false,
  insert_at? : Int32,
  class_name? : String,
  height? : Double,
) -> LineWidget {
  let widget : LineWidget = {
    doc,
    node,
    line: None,
    height,
    cover_gutter,
    no_h_scroll,
    above,
    handle_mouse_events,
    insert_at,
    class_name,
    emitter: Emitter::new(),
  }
  let cm = doc.cm
  match cm {
    Some(cm) => if no_h_scroll { cm.display.align_widgets = true }
    None => ()
  }
  ignore(
    change_line(doc, handle, "widget", (line, _) => {
      let widgets = match line.widgets {
        Some(w) => w
        None => {
          let w = []
          line.widgets = Some(w)
          w
        }
      }
      match insert_at {
        None => widgets.push(widget)
        Some(at) => widgets.insert(imin(widgets.length(), imax(0, at)), widget)
      }
      widget.line = Some(line)
      match cm {
        Some(cm) =>
          if !line_is_hidden(doc, line) {
            let above_visible = height_at_line(line) < doc.scroll_top
            update_line_height(line, line.height + widget_height(widget))
            if above_visible {
              add_to_scroll_top(cm, widget.height.unwrap_or(0.0))
            }
            cm.cur_op.unwrap().force_update = true
          }
        None => ()
      }
      true
    }),
  )
  match cm {
    Some(cm) =>
      signal_later(cm.emitter, "lineWidgetAdded", [
        Ed(cm),
        Widget(widget),
        IntArg(
          match handle {
            Num(n) => n
            Handle(l) => line_no_(l)
          },
        ),
      ])
    None => ()
  }
  widget
}

///|
fn widget_height(widget : LineWidget) -> Double {
  match widget.height {
    Some(h) => h
    None => {
      guard widget.doc.cm is Some(cm) else { return 0.0 }
      if !contains(@js.document().body().unwrap(), widget.node) {
        let mut parent_style = "position: relative;"
        if widget.cover_gutter {
          parent_style = parent_style +
            "margin-left: -" +
            px(cm.display.gutters.offset_width()) +
            ";"
        }
        if widget.no_h_scroll {
          parent_style = parent_style +
            "width: " +
            px(cm.display.wrapper.client_width()) +
            ";"
        }
        ignore(
          remove_children_and_add(
            cm.display.measure,
            elt("div", children=[widget.node], style=parent_style),
          ),
        )
      }
      let h = match widget.node.parent_node() {
        Some(p) => p.offset_height()
        None => 0.0
      }
      widget.height = Some(h)
      h
    }
  }
}

///|
/// Return true when the given mouse event happened in a widget.
fn event_in_widget(display : Display, e : @js.Event) -> Bool {
  if !e.has_target() {
    return true
  }
  let mut n : @js.Node? = Some(e.target())
  while true {
    match n {
      None => return true
      Some(node) => {
        if node == display.wrapper {
          return false
        }
        if (
            node.node_type() == 1 &&
            node.get_attribute("cm-ignore-events") == Some("true")
          ) ||
          (match node.parent_node() {
            Some(p) => p == display.sizer && !(node == display.mover)
            None => false
          }) {
          return true
        }
        n = node.parent_node()
      }
    }
  }
  false
}
