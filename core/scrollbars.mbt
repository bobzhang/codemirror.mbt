// SCROLLBARS

///|
/// Prepare DOM reads needed to update the scrollbars.
fn measure_for_scrollbars(cm : Editor) -> ScrollMeasure {
  let d = cm.display
  let gutter_w = d.gutters.offset_width()
  let doc_h = math_round(cm.doc.height() + padding_vert(cm.display))
  {
    client_height: d.scroller.client_height(),
    view_height: d.wrapper.client_height(),
    scroll_width: d.scroller.scroll_width(),
    client_width: d.scroller.client_width(),
    view_width: d.wrapper.client_width(),
    bar_left: if cm.options.fixed_gutter {
      gutter_w
    } else {
      0.0
    },
    doc_height: doc_h,
    scroll_height: doc_h + scroll_gap(cm) + d.bar_height,
    native_bar_width: d.native_bar_width,
    gutter_width: gutter_w,
  }
}

///|
priv struct NativeScrollbars {
  vert : @js.Node
  horiz : @js.Node
  mut checked_zero_width : Bool
  mut disable_horiz : Delayed?
  mut disable_vert : Delayed?
}

///|
fn NativeScrollbars::new(
  place : (@js.Node) -> Unit,
  scroll : (Double, String) -> Unit,
) -> NativeScrollbars {
  let vert = elt(
    "div",
    children=[elt("div", style="min-width: 1px")],
    class_name="CodeMirror-vscrollbar",
  )
  let horiz = elt(
    "div",
    children=[elt("div", style="height: 100%; min-height: 1px")],
    class_name="CodeMirror-hscrollbar",
  )
  vert.set_tab_index(-1)
  horiz.set_tab_index(-1)
  place(vert)
  place(horiz)
  vert.add_event_listener("scroll", _ => {
    if vert.client_height() != 0.0 {
      scroll(vert.scroll_top(), "vertical")
    }
  })
  horiz.add_event_listener("scroll", _ => {
    if horiz.client_width() != 0.0 {
      scroll(horiz.scroll_left(), "horizontal")
    }
  })
  {
    vert,
    horiz,
    checked_zero_width: false,
    disable_horiz: None,
    disable_vert: None,
  }
}

///|
impl Scrollbars for NativeScrollbars with fn update(self, measure) {
  let needs_h = measure.scroll_width > measure.client_width + 1.0
  let needs_v = measure.scroll_height > measure.client_height + 1.0
  let s_width = measure.native_bar_width
  if needs_v {
    self.vert.set_style("display", "block")
    self.vert.set_style("bottom", if needs_h { px(s_width) } else { "0" })
    let total_height = measure.view_height -
      (if needs_h { s_width } else { 0.0 })
    // A bug in IE8 can cause this value to be negative, so guard it.
    self.vert
    .first_child()
    .unwrap()
    .set_style(
      "height",
      px(
        dmax(0.0, measure.scroll_height - measure.client_height + total_height),
      ),
    )
  } else {
    self.vert.set_scroll_top(0.0)
    self.vert.set_style("display", "")
    self.vert.first_child().unwrap().set_style("height", "0")
  }
  if needs_h {
    self.horiz.set_style("display", "block")
    self.horiz.set_style("right", if needs_v { px(s_width) } else { "0" })
    self.horiz.set_style("left", px(measure.bar_left))
    let total_width = measure.view_width -
      measure.bar_left -
      (if needs_v { s_width } else { 0.0 })
    self.horiz
    .first_child()
    .unwrap()
    .set_style(
      "width",
      px(dmax(0.0, measure.scroll_width - measure.client_width + total_width)),
    )
  } else {
    self.horiz.set_style("display", "")
    self.horiz.first_child().unwrap().set_style("width", "0")
  }
  if !self.checked_zero_width && measure.client_height > 0.0 {
    if s_width == 0.0 {
      self.zero_width_hack()
    }
    self.checked_zero_width = true
  }
  (if needs_v { s_width } else { 0.0 }, if needs_h { s_width } else { 0.0 })
}

///|
impl Scrollbars for NativeScrollbars with fn set_scroll_left(self, pos) {
  if self.horiz.scroll_left() != pos {
    self.horiz.set_scroll_left(pos)
  }
  match self.disable_horiz {
    Some(d) => enable_zero_width_bar(self.horiz, d, "horiz")
    None => ()
  }
}

///|
impl Scrollbars for NativeScrollbars with fn set_scroll_top(self, pos) {
  if self.vert.scroll_top() != pos {
    self.vert.set_scroll_top(pos)
  }
  match self.disable_vert {
    Some(d) => enable_zero_width_bar(self.vert, d, "vert")
    None => ()
  }
}

///|
impl Scrollbars for NativeScrollbars with fn clear(self) {
  match self.horiz.parent_node() {
    Some(parent) => {
      ignore(parent.remove_child(self.horiz))
      ignore(parent.remove_child(self.vert))
    }
    None => ()
  }
}

///|
impl Scrollbars for NativeScrollbars with fn add_class(_) {
  None
}

///|
fn NativeScrollbars::zero_width_hack(self : NativeScrollbars) -> Unit {
  let w = if mac && !mac_ge_mountain_lion { "12px" } else { "18px" }
  self.horiz.set_style("height", w)
  self.vert.set_style("width", w)
  self.horiz.set_style("visibility", "hidden")
  self.vert.set_style("visibility", "hidden")
  self.disable_horiz = Some(Delayed::new())
  self.disable_vert = Some(Delayed::new())
}

///|
extern "js" fn element_from_point(x : Double, y : Double) -> @js.JsVal = "(x, y) => document.elementFromPoint(x, y)"

///|
fn enable_zero_width_bar(bar : @js.Node, delay : Delayed, ty : String) -> Unit {
  bar.set_style("visibility", "")
  fn maybe_disable() -> Unit {
    // To find out whether the scrollbar is still visible, we check whether
    // the element under the pixel in the bottom right corner of the
    // scrollbar box is the scrollbar box itself.
    let b = bar.get_bounding_client_rect()
    let e = if ty == "vert" {
      element_from_point(b.right() - 1.0, (b.top() + b.bottom()) / 2.0)
    } else {
      element_from_point((b.right() + b.left()) / 2.0, b.bottom() - 1.0)
    }
    if !e.strict_eq(bar.to_jsval()) {
      bar.set_style("visibility", "hidden")
    } else {
      delay.set(1000, maybe_disable)
    }
  }

  delay.set(1000, maybe_disable)
}

///|
priv struct NullScrollbars {}

///|
impl Scrollbars for NullScrollbars with fn update(_, _) {
  (0.0, 0.0)
}

///|
impl Scrollbars for NullScrollbars with fn set_scroll_left(_, _) {

}

///|
impl Scrollbars for NullScrollbars with fn set_scroll_top(_, _) {

}

///|
impl Scrollbars for NullScrollbars with fn clear(_) {

}

///|
impl Scrollbars for NullScrollbars with fn add_class(_) {
  None
}

///|
fn update_scrollbars(cm : Editor, measure : ScrollMeasure?) -> Unit {
  let measure = match measure {
    Some(m) => m
    None => measure_for_scrollbars(cm)
  }
  let mut start_width = cm.display.bar_width
  let mut start_height = cm.display.bar_height
  update_scrollbars_inner(cm, measure)
  let mut i = 0
  while (i < 4 && start_width != cm.display.bar_width) ||
        start_height != cm.display.bar_height {
    if start_width != cm.display.bar_width && cm.options.line_wrapping {
      update_heights_in_viewport(cm)
    }
    update_scrollbars_inner(cm, measure_for_scrollbars(cm))
    start_width = cm.display.bar_width
    start_height = cm.display.bar_height
    i += 1
  }
}

///|
/// Re-synchronize the fake scrollbars with the actual size of the content.
fn update_scrollbars_inner(cm : Editor, measure : ScrollMeasure) -> Unit {
  let d = cm.display
  let (right, bottom) = match d.scrollbars {
    Some(s) => s.update(measure)
    None => (0.0, 0.0)
  }
  d.bar_width = right
  d.bar_height = bottom
  d.sizer.set_style("paddingRight", px(right))
  d.sizer.set_style("paddingBottom", px(bottom))
  d.height_forcer.set_style("borderBottom", px(bottom) + " solid transparent")
  if right != 0.0 && bottom != 0.0 {
    d.scrollbar_filler.set_style("display", "block")
    d.scrollbar_filler.set_style("height", px(bottom))
    d.scrollbar_filler.set_style("width", px(right))
  } else {
    d.scrollbar_filler.set_style("display", "")
  }
  if bottom != 0.0 &&
    cm.options.cover_gutter_next_to_scrollbar &&
    cm.options.fixed_gutter {
    d.gutter_filler.set_style("display", "block")
    d.gutter_filler.set_style("height", px(bottom))
    d.gutter_filler.set_style("width", px(measure.gutter_width))
  } else {
    d.gutter_filler.set_style("display", "")
  }
}

///|
/// A factory for scrollbar implementations, given a function to place
/// nodes and a function to call on scroll.
pub type ScrollbarModel = (Editor, (@js.Node) -> Unit, (Double, String) -> Unit) -> &Scrollbars

///|
let scrollbar_models : Map[String, ScrollbarModel] = Map([])

///|
/// Register a scrollbar implementation for the `scrollbarStyle` option.
pub fn define_scrollbar_model(name : String, model : ScrollbarModel) -> Unit {
  scrollbar_models[name] = model
}

///|
fn get_scrollbar_model(name : String) -> ScrollbarModel {
  match scrollbar_models.get(name) {
    Some(m) => m
    None =>
      if name == "null" {
        (_, _, _) => NullScrollbars::{ }
      } else {
        (_, place, scroll) => NativeScrollbars::new(place, scroll)
      }
  }
}

///|
fn init_scrollbars(cm : Editor) -> Unit {
  match cm.display.scrollbars {
    Some(s) => {
      s.clear()
      match s.add_class() {
        Some(c) => rm_class(cm.display.wrapper, c)
        None => ()
      }
    }
    None => ()
  }
  let model = get_scrollbar_model(cm.options.scrollbar_style)
  let bars = model(
    cm,
    node => {
      ignore(
        cm.display.wrapper.insert_before(node, cm.display.scrollbar_filler),
      )
      // Prevent clicks in the scrollbars from killing focus
      node.add_event_listener("mousedown", _ => {
        if cm.state.focused {
          ignore(@js.set_timeout(() => cm.display.input.focus(), 0))
        }
      })
      node.set_attribute("cm-not-content", "true")
    },
    (pos, axis) => {
      if axis == "horizontal" {
        set_scroll_left(cm, pos)
      } else {
        update_scroll_top(cm, pos)
      }
    },
  )
  cm.display.scrollbars = Some(bars)
  match bars.add_class() {
    Some(c) => add_class(cm.display.wrapper, c)
    None => ()
  }
}
