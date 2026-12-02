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
impl CommandHost for Editor with fn doc(self) {
  self.doc
}

///|
impl CommandHost for Editor with fn line_wrapping(self) {
  self.options.line_wrapping
}

///|
impl CommandHost for Editor with fn word_char(self, pos) {
  let helper = self.get_helper(pos, "wordChars").map(@js.RegExp::from_jsval)
  ch => is_word_char(ch, helper?)
}

///|
impl CommandHost for Editor with fn cursor_box(self, pos) {
  cursor_coords(self, pos, "div")
}

///|
impl CommandHost for Editor with fn char_box(self, pos) {
  char_coords(self, pos, "div")
}

///|
impl CommandHost for Editor with fn hit_test(self, x, y) {
  coords_char(self, x, y)
}

///|
impl CommandHost for Editor with fn page_height(self) {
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
impl CommandHost for Editor with fn text_height(self) {
  text_height(self.display)
}

///|
impl CommandHost for Editor with fn scroll_by(self, dy) {
  add_to_scroll_top(self, dy)
}

///|
impl CommandHost for Editor with fn layout_line(self, line) {
  { cm: self, line, prepared: prepare_measure_for_line(self, line), }
}
