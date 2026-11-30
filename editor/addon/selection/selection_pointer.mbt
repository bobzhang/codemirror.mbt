// Changing the mouse cursor over the selection (port of
// addon/selection/selection-pointer.js).

///|
priv struct PointerData {
  value : String
  mousemove : (Event) -> Unit
  mouseout : (Event) -> Unit
  window_scroll : (Event) -> Unit
  mut rects : Array[@js.Rect]?
  mut mouse_x : Double?
  mut mouse_y : Double?
  mut will_update : Bool
  mut handlers : Array[(String, (Array[@core.EvArg]) -> Unit)]
}

///|
let pointer_key : String = "selectionPointer"

///|
fn pointer_data(cm : Editor) -> PointerData? {
  match cm.state().ext().get(pointer_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
extern "js" fn related_target_inside(wrapper : Node, e : Event) -> Bool = "(w, e) => w.contains(e.relatedTarget)"

///|
extern "js" fn mouse_buttons(e : Event) -> Bool = "(e) => !!(e.buttons == null ? e.which : e.buttons)"

///|
fn schedule_update(cm : Editor) -> Unit {
  guard pointer_data(cm) is Some(data) else { return }
  if !data.will_update {
    data.will_update = true
    ignore(
      @js.set_timeout(
        () => {
          update_pointer(cm)
          data.will_update = false
        },
        50,
      ),
    )
  }
}

///|
fn reset_pointer(cm : Editor) -> Unit {
  match pointer_data(cm) {
    Some(data) => {
      data.rects = None
      schedule_update(cm)
    }
    None => ()
  }
}

///|
fn update_pointer(cm : Editor) -> Unit {
  guard pointer_data(cm) is Some(data) else { return }
  if data.rects is None && data.mouse_x is Some(_) {
    let rects = []
    if cm.something_selected() {
      let mut sel = cm.display().selection_div.first_child()
      while sel is Some(s) {
        rects.push(s.get_bounding_client_rect())
        sel = s.next_sibling()
      }
    }
    data.rects = Some(rects)
  }
  let mut inside = false
  match (data.mouse_x, data.mouse_y, data.rects) {
    (Some(x), Some(y), Some(rects)) =>
      for rect in rects {
        if rect.left() <= x &&
          rect.right() >= x &&
          rect.top() <= y &&
          rect.bottom() >= y {
          inside = true
        }
      }
    _ => ()
  }
  let cursor = if inside { data.value } else { "" }
  let line_div = cm.display().line_div
  if line_div.get_style("cursor") != cursor {
    line_div.set_style("cursor", cursor)
  }
}

///|
fn init {
  @core.define_option("selectionPointer", Json::boolean(false), handler=(
    cm,
    val,
    _,
  ) => {
    match pointer_data(cm) {
      Some(data) => {
        let wrapper = cm.get_wrapper_element()
        wrapper.remove_event_listener("mousemove", data.mousemove)
        wrapper.remove_event_listener("mouseout", data.mouseout)
        @js.window().remove_event_listener("scroll", data.window_scroll)
        for h in data.handlers {
          cm.off(h.0, h.1)
        }
        cm.state().ext().remove(pointer_key)
        cm.display().line_div.set_style("cursor", "")
      }
      None => ()
    }
    if json_truthy(Some(val)) {
      let data : PointerData = {
        value: match val {
          String(s) => s
          _ => "default"
        },
        mousemove: event => {
          match pointer_data(cm) {
            Some(d) => {
              if mouse_buttons(event) {
                d.mouse_x = None
                d.mouse_y = None
              } else {
                d.mouse_x = Some(event.client_x())
                d.mouse_y = Some(event.client_y())
              }
              schedule_update(cm)
            }
            None => ()
          }
        },
        mouseout: event => {
          if !related_target_inside(cm.get_wrapper_element(), event) {
            match pointer_data(cm) {
              Some(d) => {
                d.mouse_x = None
                d.mouse_y = None
                schedule_update(cm)
              }
              None => ()
            }
          }
        },
        window_scroll: _ => reset_pointer(cm),
        rects: None,
        mouse_x: None,
        mouse_y: None,
        will_update: false,
        handlers: [],
      }
      cm.state().ext()[pointer_key] = JsVal::wrap(data)
      let wrapper = cm.get_wrapper_element()
      wrapper.add_event_listener("mousemove", data.mousemove)
      wrapper.add_event_listener("mouseout", data.mouseout)
      @js.window().add_event_listener("scroll", data.window_scroll)
      data.handlers = [
        ("cursorActivity", cm.on("cursorActivity", _ => reset_pointer(cm))),
        ("scroll", cm.on("scroll", _ => reset_pointer(cm))),
      ]
    }
  })
}
