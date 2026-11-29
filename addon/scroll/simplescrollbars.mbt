// Stylable scrollbars (port of addon/scroll/simplescrollbars.js).

///|
priv struct Bar {
  orientation : String
  scroll : (Double, String) -> Unit
  mut screen : Double
  mut total : Double
  mut size : Double
  mut pos : Double
  node : Node
  inner : Node
}

///|
extern "js" fn event_page(e : Event, axis : String) -> Double = "(e, a) => e[a]"

///|
extern "js" fn event_which(e : Event) -> Int32 = "(e) => e.which"

///|
fn Bar::new(
  cls : String,
  orientation : String,
  scroll : (Double, String) -> Unit,
) -> Bar {
  let node = @js.create_element(@js.document(), "div")
  node.set_class_name(cls + "-" + orientation)
  let inner = node.append_child(@js.create_element(@js.document(), "div"))
  let self : Bar = {
    orientation,
    scroll,
    screen: 1.0,
    total: 1.0,
    size: 1.0,
    pos: 0.0,
    node,
    inner,
  }
  let doc = @js.document()
  inner.add_event_listener("mousedown", e => {
    if event_which(e) != 1 {
      return
    }
    e.prevent_default()
    let axis = if self.orientation == "horizontal" { "pageX" } else { "pageY" }
    let start = event_page(e, axis)
    let startpos = self.pos
    let done = Ref::Ref(fn(_e : Event) {  })
    let move_ = (e : Event) => {
      if event_which(e) != 1 {
        return (done.val)(e)
      }
      self.move_to(
        startpos + (event_page(e, axis) - start) * (self.total / self.size),
      )
    }
    done.val = _ => {
      doc.remove_event_listener("mousemove", move_)
      doc.remove_event_listener("mouseup", done.val)
    }
    doc.add_event_listener("mousemove", move_)
    doc.add_event_listener("mouseup", done.val)
  })
  node.add_event_listener("click", e => {
    e.prevent_default()
    let inner_box = self.inner.get_bounding_client_rect()
    let where_ = if self.orientation == "horizontal" {
      if e.client_x() < inner_box.left() {
        -1.0
      } else if e.client_x() > inner_box.right() {
        1.0
      } else {
        0.0
      }
    } else if e.client_y() < inner_box.top() {
      -1.0
    } else if e.client_y() > inner_box.bottom() {
      1.0
    } else {
      0.0
    }
    self.move_to(self.pos + where_ * self.screen)
  })
  let on_wheel = (e : Event) => {
    let (x, y) = @core.wheel_event_pixels(e)
    let moved = if self.orientation == "horizontal" { x } else { y }
    let old_pos = self.pos
    self.move_to(self.pos + moved)
    if self.pos != old_pos {
      e.prevent_default()
    }
  }
  node.add_event_listener("mousewheel", on_wheel)
  node.add_event_listener("DOMMouseScroll", on_wheel)
  self
}

///|
fn Bar::set_pos(self : Bar, pos : Double, force~ : Bool = false) -> Bool {
  let mut pos = pos
  if pos < 0.0 {
    pos = 0.0
  }
  if pos > self.total - self.screen {
    pos = self.total - self.screen
  }
  if !force && pos == self.pos {
    return false
  }
  self.pos = pos
  self.inner.set_style(
    if self.orientation == "horizontal" {
      "left"
    } else {
      "top"
    },
    num_str(pos * (self.size / self.total)) + "px",
  )
  true
}

///|
fn Bar::move_to(self : Bar, pos : Double) -> Unit {
  if self.set_pos(pos) {
    (self.scroll)(pos, self.orientation)
  }
}

///|
let min_button_size : Double = 10.0

///|
fn Bar::update(
  self : Bar,
  scroll_size : Double,
  client_size : Double,
  bar_size : Double,
) -> Unit {
  let size_changed = self.screen != client_size ||
    self.total != scroll_size ||
    self.size != bar_size
  if size_changed {
    self.screen = client_size
    self.total = scroll_size
    self.size = bar_size
  }
  let mut button_size = self.screen * (self.size / self.total)
  if button_size < min_button_size {
    self.size -= min_button_size - button_size
    button_size = min_button_size
  }
  self.inner.set_style(
    if self.orientation == "horizontal" {
      "width"
    } else {
      "height"
    },
    num_str(button_size) + "px",
  )
  ignore(self.set_pos(self.pos, force=size_changed))
}

///|
priv struct SimpleScrollbars {
  add_class_ : String
  horiz : Bar
  vert : Bar
  mut width : Double?
}

///|
extern "js" fn computed_height_px(n : Node) -> Double =
  #|(n) => { var style = window.getComputedStyle ? window.getComputedStyle(n) : n.currentStyle; return style ? parseInt(style.height) : NaN }

///|
impl @core.Scrollbars for SimpleScrollbars with fn update(self, measure) {
  if self.width is None {
    self.width = Some(computed_height_px(self.horiz.node))
  }
  let width = match self.width {
    Some(w) if !w.is_nan() => w
    _ => 0.0
  }
  let needs_h = measure.scroll_width > measure.client_width + 1.0
  let needs_v = measure.scroll_height > measure.client_height + 1.0
  self.vert.node.set_style("display", if needs_v { "block" } else { "none" })
  self.horiz.node.set_style("display", if needs_h { "block" } else { "none" })
  if needs_v {
    self.vert.update(
      measure.scroll_height,
      measure.client_height,
      measure.view_height - (if needs_h { width } else { 0.0 }),
    )
    self.vert.node.set_style(
      "bottom",
      if needs_h {
        num_str(width) + "px"
      } else {
        "0"
      },
    )
  }
  if needs_h {
    self.horiz.update(
      measure.scroll_width,
      measure.client_width,
      measure.view_width -
      (if needs_v { width } else { 0.0 }) -
      measure.bar_left,
    )
    self.horiz.node.set_style(
      "right",
      if needs_v {
        num_str(width) + "px"
      } else {
        "0"
      },
    )
    self.horiz.node.set_style("left", num_str(measure.bar_left) + "px")
  }
  (if needs_v { width } else { 0.0 }, if needs_h { width } else { 0.0 })
}

///|
impl @core.Scrollbars for SimpleScrollbars with fn set_scroll_top(self, pos) {
  ignore(self.vert.set_pos(pos))
}

///|
impl @core.Scrollbars for SimpleScrollbars with fn set_scroll_left(self, pos) {
  ignore(self.horiz.set_pos(pos))
}

///|
impl @core.Scrollbars for SimpleScrollbars with fn clear(self) {
  match self.horiz.node.parent_node() {
    Some(parent) => {
      ignore(parent.remove_child(self.horiz.node))
      ignore(parent.remove_child(self.vert.node))
    }
    None => ()
  }
}

///|
impl @core.Scrollbars for SimpleScrollbars with fn add_class(self) {
  Some(self.add_class_)
}

///|
fn simple_scrollbars(
  cls : String,
  place : (Node) -> Unit,
  scroll : (Double, String) -> Unit,
) -> &@core.Scrollbars {
  let horiz = Bar::new(cls, "horizontal", scroll)
  place(horiz.node)
  let vert = Bar::new(cls, "vertical", scroll)
  place(vert.node)
  let bars : SimpleScrollbars = { add_class_: cls, horiz, vert, width: None, }
  bars
}

///|
fn init {
  @core.define_scrollbar_model("simple", (_, place, scroll) => {
    simple_scrollbars("CodeMirror-simplescroll", place, scroll)
  })
  @core.define_scrollbar_model("overlay", (_, place, scroll) => {
    simple_scrollbars("CodeMirror-overlayscroll", place, scroll)
  })
}
