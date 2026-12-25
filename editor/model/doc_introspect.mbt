// Accessors on document types, used by the JavaScript API layer and addons
// (the model half of introspect.mbt).

///|
pub fn Doc::emitter(self : Doc) -> Emitter[DocEvArg] {
  self.emitter
}

///|
pub fn TextMarker::emitter(self : TextMarker) -> Emitter[DocEvArg] {
  self.emitter
}

///|
pub fn LineWidget::emitter(self : LineWidget) -> Emitter[DocEvArg] {
  self.emitter
}

///|
pub fn Line::emitter(self : Line) -> Emitter[DocEvArg] {
  self.get_emitter()
}

///|
pub fn TextMarker::id(self : TextMarker) -> Int32 {
  self.id
}

///|
pub fn TextMarker::lines(self : TextMarker) -> Array[Line] {
  self.lines
}

///|
pub fn TextMarker::doc(self : TextMarker) -> Doc {
  self.doc
}

///|
pub fn TextMarker::parent(self : TextMarker) -> TextMarker? {
  self.parent
}

///|
pub fn TextMarker::shared_markers(self : TextMarker) -> Array[TextMarker]? {
  self.shared_markers
}

///|
pub fn TextMarker::primary(self : TextMarker) -> TextMarker? {
  self.primary
}

///|
pub fn TextMarker::widget_height(self : TextMarker) -> Double? {
  self.widget_height
}

///|
/// Find a marker's side and return the line handle and character.
pub fn TextMarker::find_line(self : TextMarker, side : Int32) -> (Line, Int32)? {
  self.find_line_obj(side)
}

///|
pub fn LineWidget::doc(self : LineWidget) -> Doc {
  self.doc
}

///|
pub fn LineWidget::height(self : LineWidget) -> Double? {
  self.height
}

///|
pub fn LineWidget::cover_gutter(self : LineWidget) -> Bool {
  self.cover_gutter
}

///|
pub fn LineWidget::no_h_scroll(self : LineWidget) -> Bool {
  self.no_h_scroll
}

///|
pub fn LineWidget::above(self : LineWidget) -> Bool {
  self.above
}

///|
pub fn LineWidget::handle_mouse_events(self : LineWidget) -> Bool {
  self.handle_mouse_events
}

///|
pub fn LineWidget::insert_at(self : LineWidget) -> Int32? {
  self.insert_at
}

///|
pub fn LineWidget::class_name(self : LineWidget) -> String? {
  self.class_name
}

///|
pub fn MarkedSpan::marker(self : MarkedSpan) -> TextMarker {
  self.marker
}

///|
pub fn MarkedSpan::from(self : MarkedSpan) -> Int32? {
  self.from
}

///|
pub fn MarkedSpan::to(self : MarkedSpan) -> Int32? {
  self.to
}

///|
pub fn Line::styles_array(
  self : Line,
) -> (Int32, Array[Int32], Array[String?])? {
  match self.styles {
    Some(s) => Some((s.mode_gen, s.ends, s.styles))
    None => None
  }
}

///|
pub fn Doc::history(self : Doc) -> History {
  self.history
}

///|
pub fn History::done(self : History) -> Array[HistEvent] {
  self.done
}

///|
pub fn History::undone(self : History) -> Array[HistEvent] {
  self.undone
}

///|
pub fn History::generation(self : History) -> Int32 {
  self.generation
}

///|
pub fn History::undo_depth(self : History) -> Int32 {
  self.undo_depth
}

///|
pub fn History::last_sel_origin(self : History) -> String? {
  self.last_sel_origin
}

///|
pub fn HistChange::from(self : HistChange) -> Pos {
  self.from
}

///|
pub fn HistChange::to(self : HistChange) -> Pos {
  self.to
}

///|
pub fn HistChange::text(self : HistChange) -> Array[String] {
  self.text
}

///|
#alias(new, pending_deprecated="Use `HistChange(...)` instead")
pub fn HistChange::HistChange(
  from : Pos,
  to : Pos,
  text : Array[String],
) -> HistChange {
  { from, to, text, origin: None, spans: Map([]), }
}

///|
pub fn ChangeEvent::changes(self : ChangeEvent) -> Array[HistChange] {
  self.changes
}

///|
#alias(new, pending_deprecated="Use `ChangeEvent(...)` instead")
pub fn ChangeEvent::ChangeEvent(
  changes : Array[HistChange],
  generation~ : Int32 = 0,
) -> ChangeEvent {
  { changes, generation, }
}

///|
pub fn ChangeObj::from(self : ChangeObj) -> Pos {
  self.from
}

///|
pub fn ChangeObj::to(self : ChangeObj) -> Pos {
  self.to
}

///|
pub fn ChangeObj::text(self : ChangeObj) -> Array[String] {
  self.text
}

///|
pub fn ChangeObj::origin(self : ChangeObj) -> String? {
  self.origin
}

///|
pub fn ChangeObj::removed(self : ChangeObj) -> Array[String]? {
  self.removed
}

///|
pub fn BeforeChange::from(self : BeforeChange) -> Pos {
  self.from
}

///|
pub fn BeforeChange::to(self : BeforeChange) -> Pos {
  self.to
}

///|
pub fn BeforeChange::text(self : BeforeChange) -> Array[String] {
  self.text
}

///|
pub fn BeforeChange::origin(self : BeforeChange) -> String? {
  self.origin
}

///|
pub fn BeforeChange::canceled(self : BeforeChange) -> Bool {
  self.canceled
}

///|
pub fn BeforeSelectionChange::ranges(
  self : BeforeSelectionChange,
) -> Array[Range] {
  self.ranges
}

///|
pub fn BeforeSelectionChange::origin(self : BeforeSelectionChange) -> String? {
  self.origin
}
