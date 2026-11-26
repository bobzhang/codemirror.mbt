// Accessors used by the JavaScript API layer and addons.

///|
pub fn Editor::emitter(self : Editor) -> Emitter {
  self.emitter
}

///|
pub fn Doc::emitter(self : Doc) -> Emitter {
  self.emitter
}

///|
pub fn TextMarker::emitter(self : TextMarker) -> Emitter {
  self.emitter
}

///|
pub fn LineWidget::emitter(self : LineWidget) -> Emitter {
  self.emitter
}

///|
pub fn Line::emitter(self : Line) -> Emitter {
  self.get_emitter()
}

///|
pub fn Editor::trigger_event(self : Editor, ty : String, e : @js.Event) -> Unit {
  match ty {
    "keydown" => self.trigger_on_key_down(e)
    "keypress" => self.trigger_on_key_press(e)
    "keyup" => self.trigger_on_key_up(e)
    "mousedown" => self.trigger_on_mouse_down(e)
    _ => ()
  }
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
pub fn HistChange::new(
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
pub fn ChangeEvent::new(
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

///|
pub fn Coords::left(self : Coords) -> Double {
  self.left
}

///|
pub fn Coords::right(self : Coords) -> Double {
  self.right
}

///|
pub fn Coords::top(self : Coords) -> Double {
  self.top
}

///|
pub fn Coords::bottom(self : Coords) -> Double {
  self.bottom
}

///|
pub fn Coords::other(self : Coords) -> Coords? {
  self.other
}

///|
pub fn Pos::line(self : Pos) -> Int32 {
  self.line
}

///|
pub fn Pos::ch(self : Pos) -> Int32 {
  self.ch
}

///|
pub fn Pos::sticky(self : Pos) -> Sticky? {
  self.sticky
}

///|
pub fn Pos::x_rel(self : Pos) -> Double {
  self.x_rel
}

///|
pub fn Pos::outside(self : Pos) -> Int32 {
  self.outside
}

///|
pub fn Pos::hit_side(self : Pos) -> Bool {
  self.hit_side
}

///|
pub fn Display::view_from(self : Display) -> Int32 {
  self.view_from
}

///|
pub fn Display::view_to(self : Display) -> Int32 {
  self.view_to
}

///|
pub fn Display::view_lines(
  self : Display,
) -> Array[(Line, @js.Node?, Int32, @js.Node?)] {
  self.view.map(v => (v.line, v.node, v.size, v.text))
}

///|
pub fn Display::wrapper(self : Display) -> @js.Node {
  self.wrapper
}

///|
pub fn Display::scroller(self : Display) -> @js.Node {
  self.scroller
}

///|
pub fn Display::line_div(self : Display) -> @js.Node {
  self.line_div
}

///|
pub fn Display::line_space(self : Display) -> @js.Node {
  self.line_space
}

///|
pub fn Display::sizer(self : Display) -> @js.Node {
  self.sizer
}

///|
pub fn Display::mover(self : Display) -> @js.Node {
  self.mover
}

///|
pub fn Display::gutters(self : Display) -> @js.Node {
  self.gutters
}

///|
pub fn Display::cursor_div(self : Display) -> @js.Node {
  self.cursor_div
}

///|
pub fn Display::selection_div(self : Display) -> @js.Node {
  self.selection_div
}

///|
pub fn Display::measure_node(self : Display) -> @js.Node {
  self.measure
}

///|
pub fn Display::line_measure(self : Display) -> @js.Node {
  self.line_measure
}

///|
pub fn Display::input(self : Display) -> &InputStyle {
  self.input
}

///|
pub fn Display::shift(self : Display) -> Bool {
  self.shift
}

///|
pub fn Display::set_shift(self : Display, v : Bool) -> Unit {
  self.shift = v
}

///|
pub fn Display::bar_width(self : Display) -> Double {
  self.bar_width
}

///|
pub fn Display::bar_height(self : Display) -> Double {
  self.bar_height
}

///|
pub fn Display::native_bar_width(self : Display) -> Double {
  self.native_bar_width
}

///|
pub fn Display::view_offset(self : Display) -> Double {
  self.view_offset
}

///|
pub fn Display::max_line(self : Display) -> Line? {
  self.max_line
}

///|
pub fn Display::cached_text_height(self : Display) -> Double? {
  self.cached_text_height
}

///|
pub fn Display::external_measured_line(self : Display) -> Line? {
  self.external_measured.map(v => v.line)
}

///|
pub fn Display::gutter_specs(self : Display) -> Array[GutterSpec] {
  self.gutter_specs
}

///|
pub fn GutterSpec::class_name(self : GutterSpec) -> String {
  self.class_name
}

///|
pub fn Operation::id(self : Operation) -> Int32 {
  self.id
}

///|
pub fn Operation::set_force_update(self : Operation) -> Unit {
  self.force_update = true
}

///|
pub fn Operation::set_selection_changed(self : Operation) -> Unit {
  self.selection_changed = true
}

///|
pub fn Editor::core_option_names() -> Array[String] {
  core_option_names.copy()
}

///|
pub fn Overlay::mode(self : Overlay) -> @mode.Mode {
  self.mode
}

///|
pub fn EditorState::overlays(self : EditorState) -> Array[Overlay] {
  self.overlays
}

///|
pub fn EditorState::focused(self : EditorState) -> Bool {
  self.focused
}

///|
pub fn EditorState::overwrite(self : EditorState) -> Bool {
  self.overwrite
}

///|
pub fn EditorState::key_seq(self : EditorState) -> String? {
  self.key_seq
}

///|
pub fn EditorState::ext(self : EditorState) -> Map[String, @js.JsVal] {
  self.ext
}

///|
pub fn EditorState::key_maps(self : EditorState) -> Array[KeyMap] {
  self.key_maps
}

///|
pub fn Selection::from_ranges(
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  Selection::new(ranges, prim_index)
}

///|
pub fn KeyMap::bindings(self : KeyMap) -> Map[String, KeyBinding] {
  self.bindings
}

///|
pub fn KeyMap::fallthrough(self : KeyMap) -> Array[KeyMapRef] {
  self.fallthrough
}

///|
pub fn KeyMap::set_call(
  self : KeyMap,
  f : (String, Editor) -> KeyBinding?,
) -> Unit {
  self.call = Some(f)
}

///|
pub fn KeyMap::set_dyn_fallthrough(
  self : KeyMap,
  f : () -> Array[KeyMapRef],
) -> Unit {
  self.dyn_fallthrough = Some(f)
}

///|
pub fn KeyMap::set_attach(self : KeyMap, f : (Editor, KeyMap?) -> Unit) -> Unit {
  self.attach = Some(f)
}

///|
pub fn KeyMap::set_detach(self : KeyMap, f : (Editor, KeyMap?) -> Unit) -> Unit {
  self.detach = Some(f)
}

///|
pub fn KeyMap::name(self : KeyMap) -> String? {
  self.name
}
