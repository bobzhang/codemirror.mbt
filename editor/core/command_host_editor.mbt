// The browser editor as a command host: DOM measurement.

///|
priv struct EditorLineLayout {
  cm : Editor
  line : Line
  prepared : PreparedMeasure
}

///|
impl LineLayout for EditorLineLayout with fn char_top(self, ch) {
  measure_char_prepared(self.cm, self.prepared, ch).top
}

///|
impl LineLayout for EditorLineLayout with fn wrapped_extent(self, ch) {
  wrapped_line_extent_char(self.cm, self.line, Some(self.prepared), ch)
}

///|
pub impl CommandHost for Editor with fn doc(self) {
  self.doc
}

///|
pub impl CommandHost for Editor with fn line_wrapping(self) {
  self.options.line_wrapping
}

///|
pub impl CommandHost for Editor with fn word_char(self, pos) {
  let helper = self.get_helper(pos, "wordChars").map(@js.RegExp::from_jsval)
  ch => is_word_char(ch, helper?)
}

///|
pub impl CommandHost for Editor with fn cursor_box(self, pos) {
  cursor_coords(self, pos, "div")
}

///|
pub impl CommandHost for Editor with fn char_box(self, pos) {
  char_coords(self, pos, "div")
}

///|
pub impl CommandHost for Editor with fn hit_test(self, x, y) {
  coords_char(self, x, y)
}

///|
pub impl CommandHost for Editor with fn page_height(self) {
  let wh = self.win().inner_height()
  dmin(
    self.display.wrapper.client_height(),
    if wh != 0.0 {
      wh
    } else {
      self.owner_doc().document_element().unwrap().client_height()
    },
  )
}

///|
pub impl CommandHost for Editor with fn text_height(self) {
  text_height(self.display)
}

///|
pub impl CommandHost for Editor with fn scroll_by(self, dy) {
  // Scrolling is resolved at the end of an operation.
  self.op(() => add_to_scroll_top(self, dy))
}

///|
pub impl CommandHost for Editor with fn line_right_edge(self) {
  self.display.line_div.offset_width() + 100.0
}

///|
pub impl CommandHost for Editor with fn run_op(self, f) {
  self.op(f)
}

///|
pub impl CommandHost for Editor with fn shift_held(self) {
  self.display.shift
}

///|
pub impl CommandHost for Editor with fn rtl_move_visually(self) {
  self.options.rtl_move_visually
}

///|
pub impl CommandHost for Editor with fn ensure_cursor_visible(self) {
  // Scrolling is resolved at the end of an operation.
  self.op(() => ensure_cursor_visible(self))
}

///|
pub impl CommandHost for Editor with fn tab_size(self) {
  self.options.tab_size
}

///|
pub impl CommandHost for Editor with fn indent_selection(self, how) {
  Editor::indent_selection(self, how)
}

///|
pub impl CommandHost for Editor with fn indent_line(self, n, aggressive) {
  Editor::indent_line(self, n, aggressive~)
}

///|
pub impl CommandHost for Editor with fn toggle_overwrite(self) {
  Editor::toggle_overwrite(self)
}

///|
pub impl CommandHost for Editor with fn exec_command(self, name) {
  Editor::exec_command(self, name)
}

///|
pub impl CommandHost for Editor with fn layout_line(self, line) {
  { cm: self, line, prepared: prepare_measure_for_line(self, line), }
}
