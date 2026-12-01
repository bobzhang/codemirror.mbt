// Line widgets are block elements displayed above or below a line.

///|
pub fn LineWidget::clear(self : LineWidget) -> Unit {
  guard self.line is Some(line) else { return }
  let host = self.doc.host()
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
  match host {
    Some(host) => host.line_widget_cleared(self, line, no, height)
    None => ()
  }
}

///|
pub fn LineWidget::changed(self : LineWidget) -> Unit {
  let old_h = self.height.unwrap_or(0.0)
  let host = self.doc.host()
  guard self.line is Some(line) else { return }
  self.height = None
  let diff = widget_height(self) - old_h
  if diff == 0.0 {
    return
  }
  if !line_is_hidden(self.doc, line) {
    update_line_height(line, line.height + diff)
  }
  match host {
    Some(host) => host.line_widget_changed(self, line, diff)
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
  let host = doc.host()
  match host {
    Some(host) => if no_h_scroll { host.widgets_need_alignment() }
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
      match host {
        Some(host) =>
          if !line_is_hidden(doc, line) {
            let above_visible = height_at_line(line) < doc.scroll_top
            update_line_height(line, line.height + widget_height(widget))
            host.line_widget_added(widget.height.unwrap_or(0.0), above_visible)
          }
        None => ()
      }
      true
    }),
  )
  match host {
    Some(host) =>
      host.signal_line_widget_added(
        widget,
        match handle {
          Num(n) => n
          Handle(l) => line_no_(l)
        },
      )
    None => ()
  }
  widget
}

///|
fn widget_height(widget : LineWidget) -> Double {
  match widget.height {
    Some(h) => h
    None => {
      guard widget.doc.host() is Some(host) else { return 0.0 }
      let h = host.measure_line_widget(widget)
      widget.height = Some(h)
      h
    }
  }
}
