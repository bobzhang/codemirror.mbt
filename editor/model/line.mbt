// LINE DATA STRUCTURE (model part).

///|
fn Line::new(
  text : String,
  marked_spans : Array[MarkedSpan]?,
  estimate_height : ((Line) -> Double)?,
) -> Line {
  let line : Line = {
    text,
    marked_spans: None,
    height: 1.0,
    parent: None,
    state_after: None,
    exact_after: None,
    styles: None,
    style_classes: None,
    order: NotComputed,
    gutter_markers: None,
    text_class: None,
    bg_class: None,
    wrap_class: None,
    gutter_class: None,
    widgets: None,
    emitter: None,
  }
  attach_marked_spans(line, marked_spans)
  line.height = match estimate_height {
    Some(f) => f(line)
    None => 1.0
  }
  line
}

///|
pub fn Line::line_no(self : Line) -> Int32? {
  line_no(self)
}

///|
pub fn Line::text(self : Line) -> String {
  self.text
}

///|
pub fn Line::height(self : Line) -> Double {
  self.height
}

///|
pub fn Line::marked_spans(self : Line) -> Array[MarkedSpan] {
  self.marked_spans.unwrap_or([])
}

///|
pub fn Line::widgets(self : Line) -> Array[LineWidget] {
  self.widgets.unwrap_or([])
}

///|
pub fn Line::gutter_markers(self : Line) -> Map[String, ViewNode]? {
  self.gutter_markers
}

///|
pub fn Line::text_class(self : Line) -> String? {
  self.text_class
}

///|
pub fn Line::bg_class(self : Line) -> String? {
  self.bg_class
}

///|
pub fn Line::wrap_class(self : Line) -> String? {
  self.wrap_class
}

///|
pub fn Line::gutter_class(self : Line) -> String? {
  self.gutter_class
}

///|
pub fn Line::state_after(self : Line) -> &@mode.ModeState? {
  self.state_after.map(s => s.state)
}

///|
/// Change the content (text, markers) of a line. Automatically invalidates
/// cached information and tries to re-estimate the line's height.
fn update_line(
  line : Line,
  text : String,
  marked_spans : Array[MarkedSpan]?,
  estimate_height : ((Line) -> Double)?,
) -> Unit {
  line.text = text
  line.state_after = None
  line.exact_after = None
  line.styles = None
  line.order = NotComputed
  detach_marked_spans(line)
  attach_marked_spans(line, marked_spans)
  let est_height = match estimate_height {
    Some(f) => f(line)
    None => 1.0
  }
  if est_height != line.height {
    update_line_height(line, est_height)
  }
}

///|
/// Detach a line from the document tree and its markers.
fn clean_up_line(line : Line) -> Unit {
  line.parent = None
  detach_marked_spans(line)
}
