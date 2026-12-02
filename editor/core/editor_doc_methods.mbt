// Doc methods proxied on the editor, for convenience (as in CodeMirror).

///|
pub fn Editor::get_value(self : Editor, line_sep? : String) -> String {
  self.doc.get_value(line_sep?)
}

///|
pub fn Editor::set_value(self : Editor, code : String) -> Unit {
  self.doc.set_value(code)
}

///|
pub fn Editor::get_range(
  self : Editor,
  from : Pos,
  to : Pos,
  line_sep? : String,
) -> String {
  self.doc.get_range(from, to, line_sep?)
}

///|
pub fn Editor::replace_range(
  self : Editor,
  code : String,
  from : Pos,
  to? : Pos,
  origin? : String,
) -> Unit {
  self.doc.replace_range(code, from, to?, origin?)
}

///|
pub fn Editor::get_line(self : Editor, n : Int32) -> String? {
  self.doc.get_line(n)
}

///|
pub fn Editor::get_line_handle(self : Editor, n : Int32) -> Line? {
  self.doc.get_line_handle(n)
}

///|
pub fn Editor::line_count(self : Editor) -> Int32 {
  self.doc.line_count()
}

///|
pub fn Editor::first_line(self : Editor) -> Int32 {
  self.doc.first_line()
}

///|
pub fn Editor::last_line(self : Editor) -> Int32 {
  self.doc.last_line()
}

///|
pub fn Editor::clip_pos(self : Editor, pos : Pos) -> Pos {
  self.doc.clip_pos(pos)
}

///|
pub fn Editor::get_cursor(self : Editor, which~ : String = "head") -> Pos {
  self.doc.get_cursor(which~)
}

///|
pub fn Editor::list_selections(self : Editor) -> Array[Range] {
  self.doc.list_selections()
}

///|
pub fn Editor::something_selected(self : Editor) -> Bool {
  self.doc.something_selected()
}

///|
pub fn Editor::set_cursor(
  self : Editor,
  pos : Pos,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.doc.set_cursor(pos, scroll~, origin?)
}

///|
pub fn Editor::set_selection(
  self : Editor,
  anchor : Pos,
  head? : Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  self.doc.set_selection(anchor, head?, scroll~, origin?, bias?)
}

///|
pub fn Editor::extend_selection(
  self : Editor,
  head : Pos,
  other? : Pos,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.doc.extend_selection(head, other?, scroll~, origin?)
}

///|
pub fn Editor::extend_selections_by(
  self : Editor,
  f : (Range) -> Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  self.doc.extend_selections_by(f, scroll~, origin?, bias?)
}

///|
pub fn Editor::set_selections(
  self : Editor,
  ranges : Array[Range],
  primary? : Int32,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.doc.set_selections(ranges, primary?, scroll~, origin?)
}

///|
pub fn Editor::add_selection(self : Editor, anchor : Pos, head? : Pos) -> Unit {
  self.doc.add_selection(anchor, head?)
}

///|
pub fn Editor::get_selection(self : Editor, line_sep? : String) -> String {
  self.doc.get_selection(line_sep?)
}

///|
pub fn Editor::get_selections(
  self : Editor,
  line_sep? : String,
) -> Array[String] {
  self.doc.get_selections(line_sep?)
}

///|
pub fn Editor::replace_selection(
  self : Editor,
  code : String,
  collapse? : String,
  origin~ : String = "+input",
) -> Unit {
  self.doc.replace_selection(code, collapse?, origin~)
}

///|
pub fn Editor::replace_selections(
  self : Editor,
  code : Array[String],
  collapse? : String,
  origin? : String,
) -> Unit {
  self.doc.replace_selections(code, collapse?, origin?)
}

///|
pub fn Editor::undo(self : Editor) -> Unit {
  self.doc.undo()
}

///|
pub fn Editor::redo(self : Editor) -> Unit {
  self.doc.redo()
}

///|
pub fn Editor::mark_text(
  self : Editor,
  from : Pos,
  to : Pos,
  options~ : MarkOptions = MarkOptions::new(),
) -> TextMarker {
  self.doc.mark_text(from, to, options~)
}

///|
pub fn Editor::set_bookmark(
  self : Editor,
  pos : Pos,
  widget? : @js.Node,
  insert_left~ : Bool = false,
) -> TextMarker {
  self.doc.set_bookmark(
    pos,
    widget?=widget.map(ViewNode::of_node),
    insert_left~,
  )
}

///|
pub fn Editor::find_marks_at(self : Editor, pos : Pos) -> Array[TextMarker] {
  self.doc.find_marks_at(pos)
}

///|
pub fn Editor::get_all_marks(self : Editor) -> Array[TextMarker] {
  self.doc.get_all_marks()
}

///|
pub fn Editor::add_line_class(
  self : Editor,
  line : LineRef,
  where_ : String,
  cls : String,
) -> Line? {
  self.doc.add_line_class(line, where_, cls)
}

///|
pub fn Editor::remove_line_class(
  self : Editor,
  line : LineRef,
  where_ : String,
  cls? : String,
) -> Line? {
  self.doc.remove_line_class(line, where_, cls?)
}

///|
pub fn Editor::set_gutter_marker(
  self : Editor,
  line : LineRef,
  gutter_id : String,
  value : @js.Node?,
) -> Line? {
  self.doc.set_gutter_marker(line, gutter_id, value.map(ViewNode::of_node))
}

///|
pub fn Editor::clear_gutter(self : Editor, gutter_id : String) -> Unit {
  self.doc.clear_gutter(gutter_id)
}

///|
pub fn Editor::line_info(self : Editor, line : LineRef) -> LineInfo? {
  self.doc.line_info(line)
}

///|
pub fn Editor::add_line_widget(
  self : Editor,
  line : LineRef,
  node : @js.Node,
  cover_gutter~ : Bool = false,
  no_h_scroll~ : Bool = false,
  above~ : Bool = false,
  handle_mouse_events~ : Bool = false,
  insert_at? : Int32,
  class_name? : String,
  height? : Double,
) -> LineWidget {
  self.doc.add_line_widget(
    line,
    ViewNode::of_node(node),
    cover_gutter~,
    no_h_scroll~,
    above~,
    handle_mouse_events~,
    insert_at?,
    class_name?,
    height?,
  )
}

///|
pub fn Editor::pos_from_index(self : Editor, off : Int32) -> Pos {
  self.doc.pos_from_index(off)
}

///|
pub fn Editor::index_from_pos(self : Editor, pos : Pos) -> Int32 {
  self.doc.index_from_pos(pos)
}

///|
pub fn Editor::get_mode(self : Editor) -> @mode.Mode {
  self.doc.mode
}

///|
pub fn Editor::mode_config(self : Editor) -> @mode.ModeConfig {
  @mode.ModeConfig::new(
    indent_unit=self.options.indent_unit,
    tab_size=self.options.tab_size,
    extra=self.options.extra,
  )
}
