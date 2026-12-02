// What CodeMirror's editing commands need from the editor that runs them,
// beyond the document: the mode's word characters, and layout for the
// commands that move by what is on screen (vertical and page motion, visual
// line ends, bidi). The browser editor implements it with DOM measurement; a
// native host can implement it with its own text layout (for a monospace font,
// with column arithmetic).
//
// Coordinates are in one line space chosen by the host, used consistently by
// the boxes and `hit_test`: x from the left of the text, y growing downwards.
// The browser editor uses its line container's coordinates (CodeMirror's
// "div" mode); a native host can use document coordinates. Vertical motion
// stops at y <= 0 and y >= the document height, as upstream does.

///|
/// Layout of one line, prepared once for several queries.
pub(open) trait LineLayout {
  /// The top of the character at `ch`.
  fn char_top(Self, Int32) -> Double
  /// The `[start, end)` character range of the visual line (when the line
  /// wraps) that contains `ch`.
  fn wrapped_extent(Self, Int32) -> (Int32, Int32)
}

///|
pub(open) trait CommandHost {
  /// The document the commands edit.
  fn doc(Self) -> Doc
  /// Whether long lines wrap.
  fn line_wrapping(Self) -> Bool
  /// Whether a character is a word character at `pos` (the mode's
  /// `wordChars` helper, if any).
  fn word_char(Self, Pos) -> (String) -> Bool
  /// The box of a cursor at `pos`.
  fn cursor_box(Self, Pos) -> Coords
  /// The box of the character at `pos`.
  fn char_box(Self, Pos) -> Coords
  /// The position at a point; `outside` says whether the point was beyond
  /// the text.
  fn hit_test(Self, Double, Double) -> Pos
  /// The height of a page, for page motion.
  fn page_height(Self) -> Double
  /// The height of a line of text.
  fn text_height(Self) -> Double
  /// Scroll vertically by a distance.
  fn scroll_by(Self, Double) -> Unit
  /// Prepare a line's layout for queries.
  fn layout_line(Self, Line) -> &LineLayout
  /// The x coordinate past the end of any line, for finding a visual line's
  /// end.
  fn line_right_edge(Self) -> Double
  /// Run `f` as one editor operation (one display update, one history event
  /// per origin).
  fn run_op(Self, () -> Unit) -> Unit
  /// Whether Shift is held, so motion extends the selection. The document's
  /// `DocHost` must report the same state (see `install_builtin_commands`).
  fn shift_held(Self) -> Bool
  /// Whether horizontal motion in right-to-left text follows the screen.
  fn rtl_move_visually(Self) -> Bool
  /// Scroll so that the primary cursor is visible.
  fn ensure_cursor_visible(Self) -> Unit
  /// The width of a tab, in columns.
  fn tab_size(Self) -> Int32
  /// Indent the selected lines: "smart", "prev", "add" or "subtract".
  fn indent_selection(Self, String) -> Unit
  /// Indent a line in the host's default way. With `aggressive`, a
  /// whitespace-only line is indented too, and when the mode cannot compute an
  /// indentation the previous line's is used (instead of leaving the line).
  fn indent_line(Self, Int32, Bool) -> Unit
  /// Toggle overwrite mode.
  fn toggle_overwrite(Self) -> Unit
  /// Run the command currently registered under a name (it may have been
  /// overridden), raising `Pass` if it declines.
  fn exec_command(Self, String) -> Unit raise
}
