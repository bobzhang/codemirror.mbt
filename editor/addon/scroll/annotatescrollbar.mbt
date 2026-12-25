// Annotations on the scrollbar (port of addon/scroll/annotatescrollbar.js).

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
using @js {type Node, type JsVal, type Event}

///|
/// A range to mark on the scrollbar.
pub(all) struct ScrollAnnotation {
  from : Pos
  to : Pos
  id : String?
}

///|
pub struct AnnotationOptions {
  class_name : String
  scroll_button_height : Int32?
  listen_for_changes : Bool
}

///|
#alias(new, pending_deprecated="Use `AnnotationOptions(...)` instead")
pub fn AnnotationOptions::AnnotationOptions(
  class_name~ : String = "",
  scroll_button_height? : Int32,
  listen_for_changes~ : Bool = true,
) -> AnnotationOptions {
  { class_name, scroll_button_height, listen_for_changes, }
}

///|
/// Marks on an editor's scrollbar.
pub struct Annotation {
  cm : Editor
  options : AnnotationOptions
  button_height : Int32
  mut annotations : Array[ScrollAnnotation]
  mut do_redraw : Int32?
  mut do_update : Int32?
  div : Node
  mut h_scale : Double
  handlers : Array[(String, (Array[@core.EvArg]) -> Unit)]
}

///|
/// `cm.display.barWidth` (as JS code may have set it).
fn bar_width(cm : Editor) -> Double {
  let w = @jsapi.editor_to_js(cm)
  if w.is_nullish() {
    cm.display().bar_width()
  } else {
    w.get("display").get("barWidth").as_double()
  }
}

///|
fn bar_height(cm : Editor) -> Double {
  let w = @jsapi.editor_to_js(cm)
  if w.is_nullish() {
    cm.display().bar_height()
  } else {
    w.get("display").get("barHeight").as_double()
  }
}

///|
fn json_int(j : Json) -> Int32 {
  match j {
    Number(n, ..) => n.to_int()
    _ => 0
  }
}

///|
/// Start annotating the scrollbar of `cm`.
pub fn annotate_scrollbar(
  cm : Editor,
  options : AnnotationOptions,
) -> Annotation {
  let button_height = match options.scroll_button_height {
    Some(h) if h != 0 => h
    _ => json_int(cm.get_option("scrollButtonHeight"))
  }
  let div = cm
    .get_wrapper_element()
    .append_child(@js.create_element(@js.document(), "div"))
  div.set_css_text(
    "position: absolute; right: 0; top: 0; z-index: 7; pointer-events: none",
  )
  let self : Annotation = {
    cm,
    options,
    button_height,
    annotations: [],
    do_redraw: None,
    do_update: None,
    div,
    h_scale: @double.not_a_number,
    handlers: [],
  }
  ignore(self.compute_scale())
  let schedule_redraw = (delay : Int32) => {
    match self.do_redraw {
      Some(t) => @js.clear_timeout(t)
      None => ()
    }
    self.do_redraw = Some(@js.set_timeout(() => self.redraw(), delay))
  }
  let resize_handler = (_ : Array[@core.EvArg]) => {
    match self.do_update {
      Some(t) => @js.clear_timeout(t)
      None => ()
    }
    self.do_update = Some(
      @js.set_timeout(
        () => if self.compute_scale() { schedule_redraw(20) },
        100,
      ),
    )
  }
  for ty in ["refresh", "markerAdded", "markerCleared"] {
    self.handlers.push((ty, cm.on(ty, resize_handler)))
  }
  if options.listen_for_changes {
    self.handlers.push(("changes", cm.on("changes", _ => schedule_redraw(250))))
  }
  self
}

///|
/// Recompute the scale; returns whether it changed.
pub fn Annotation::compute_scale(self : Annotation) -> Bool {
  let cm = self.cm
  let h_scale = (
      cm.get_wrapper_element().client_height() -
      bar_height(cm) -
      self.button_height.to_double() * 2.0
    ) /
    cm.get_scroller_element().scroll_height()
  if h_scale != self.h_scale {
    self.h_scale = h_scale
    true
  } else {
    false
  }
}

///|
/// Show `annotations` (sorted by position).
pub fn Annotation::update(
  self : Annotation,
  annotations : Array[ScrollAnnotation],
) -> Unit {
  self.annotations = annotations
  self.redraw()
}

///|
pub fn Annotation::redraw(self : Annotation, compute~ : Bool = true) -> Unit {
  if compute {
    ignore(self.compute_scale())
  }
  let cm = self.cm
  let h_scale = self.h_scale
  let frag = @js.create_fragment(@js.document())
  let anns = self.annotations
  let wrapping = json_truthy(cm.get_option("lineWrapping"))
  let single_line_h = if wrapping {
    cm.default_text_height() * 1.5
  } else {
    0.0
  }
  let mut cur_line : Int32? = None
  let mut cur_line_obj : @model.Line? = None
  let get_y = (pos : Pos, top : Bool) => {
    if cur_line != Some(pos.line) {
      cur_line = Some(pos.line)
      let obj = cm.get_line_handle(pos.line).unwrap()
      let visual = cm.get_doc().get_line_handle_visual_start(Handle(obj))
      if !physical_equal(visual, obj) {
        cur_line = cm.get_doc().get_line_number(visual)
        cur_line_obj = Some(visual)
      } else {
        cur_line_obj = Some(obj)
      }
    }
    let line = cur_line_obj.unwrap()
    if line.widgets().length() > 0 ||
      (wrapping && line.height() > single_line_h) {
      let c = cm.char_coords(pos, mode="local")
      if top {
        c.top()
      } else {
        c.bottom()
      }
    } else {
      let top_y = cm.height_at_line(Handle(line), mode="local")
      top_y + (if top { 0.0 } else { line.height() })
    }
  }
  let last_line = cm.last_line()
  let bar_w = bar_width(cm)
  if bar_w != 0.0 {
    let mut next_top : Double? = None
    let mut i = 0
    while i < anns.length() {
      let mut ann = anns[i]
      if ann.to.line > last_line {
        i += 1
        continue
      }
      let top = match next_top {
        Some(t) if t != 0.0 => t
        _ => get_y(ann.from, true) * h_scale
      }
      let mut bottom = get_y(ann.to, false) * h_scale
      while i < anns.length() - 1 {
        if anns[i + 1].to.line > last_line {
          break
        }
        let nt = get_y(anns[i + 1].from, true) * h_scale
        next_top = Some(nt)
        if nt > bottom + 0.9 {
          break
        }
        i += 1
        ann = anns[i]
        bottom = get_y(ann.to, false) * h_scale
      }
      if bottom == top {
        i += 1
        continue
      }
      let height = if bottom - top > 3.0 { bottom - top } else { 3.0 }
      let elt = frag.append_child(@js.create_element(@js.document(), "div"))
      elt.set_css_text(
        "position: absolute; right: 0px; width: " +
        num_str(if bar_w - 1.0 > 2.0 { bar_w - 1.0 } else { 2.0 }) +
        "px; top: " +
        num_str(top + self.button_height.to_double()) +
        "px; height: " +
        num_str(height) +
        "px",
      )
      elt.set_class_name(self.options.class_name)
      match ann.id {
        Some(id) if id != "" => elt.set_attribute("annotation-id", id)
        _ => ()
      }
      i += 1
    }
  }
  self.div.set_text_content("")
  ignore(self.div.append_child(frag))
}

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
/// Remove the annotations.
pub fn Annotation::clear(self : Annotation) -> Unit {
  for h in self.handlers {
    self.cm.off(h.0, h.1)
  }
  match self.div.parent_node() {
    Some(p) => ignore(p.remove_child(self.div))
    None => ()
  }
}

///|
fn json_truthy(j : Json) -> Bool {
  match j {
    Null | False => false
    Number(n, ..) => n != 0.0
    String(s) => s != ""
    _ => true
  }
}

///|
fn init {
  @core.define_option("scrollButtonHeight", Json::number(0.0))
}
