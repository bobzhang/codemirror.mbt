// The headless editor as a command host: the document, the options, and a
// monospace layout in document coordinates (x from the left of the text, y
// from the top of the first line).

///|
/// The cell column where the code unit at `ch` of `text` starts (see
/// `cell_width`).
fn column_at(text : String, ch : Int32, tab_size : Int32) -> Int32 {
  let mut col = 0
  let end = ch.min(text.length())
  for i = 0; i < end; i = i + 1 {
    col += cell_width(text, i, col, tab_size)
  }
  col
}

///|
/// The cells of the monospace layout that the code unit at `i` of `text`
/// takes when it starts at column `col`: a tab reaches the next tab stop; a
/// wide character (East Asian Wide or Fullwidth, or an emoji) takes two, a
/// surrogate pair's second unit and an extending character none, and
/// anything else one. Hosts drawing the layout use the same rule.
pub fn cell_width(
  text : String,
  i : Int32,
  col : Int32,
  tab_size : Int32,
) -> Int32 {
  let c = text.code_unit_at(i)
  if c == '\t' {
    let t = if tab_size > 0 { tab_size } else { 8 }
    t - col % t
  } else if c.is_trailing_surrogate() &&
    i > 0 &&
    text.code_unit_at(i - 1).is_leading_surrogate() {
    0
  } else if c.is_leading_surrogate() &&
    i + 1 < text.length() &&
    text.code_unit_at(i + 1).is_trailing_surrogate() {
    let hi = c.to_int() - 0xD800
    let lo = text.code_unit_at(i + 1).to_int() - 0xDC00
    if is_wide(0x10000 + (hi << 10) + lo) {
      2
    } else {
      1
    }
  } else if c.to_int() >= 0x300 &&
    // (Nothing below U+0300 extends: no string for ordinary text.)
    @commands.is_extending_char(text.unsafe_view(start=i, end=i + 1).to_owned()) {
    0
  } else if is_wide(c.to_int()) {
    2
  } else {
    1
  }
}

///|
/// Whether a code point is drawn two cells wide: the East Asian Wide and
/// Fullwidth blocks (CJK, kana, Hangul, fullwidth forms) and the emoji
/// blocks.
fn is_wide(cp : Int32) -> Bool {
  cp >= 0x1100 &&
  (
    cp <= 0x115F ||
    (cp >= 0x2E80 && cp <= 0x303E) ||
    (cp >= 0x3041 && cp <= 0x33FF) ||
    (cp >= 0x3400 && cp <= 0x4DBF) ||
    (cp >= 0x4E00 && cp <= 0x9FFF) ||
    (cp >= 0xA000 && cp <= 0xA4CF) ||
    (cp >= 0xA960 && cp <= 0xA97F) ||
    (cp >= 0xAC00 && cp <= 0xD7A3) ||
    (cp >= 0xF900 && cp <= 0xFAFF) ||
    (cp >= 0xFE10 && cp <= 0xFE19) ||
    (cp >= 0xFE30 && cp <= 0xFE6F) ||
    (cp >= 0xFF00 && cp <= 0xFF60) ||
    (cp >= 0xFFE0 && cp <= 0xFFE6) ||
    (cp >= 0x1F300 && cp <= 0x1F64F) ||
    (cp >= 0x1F680 && cp <= 0x1F6FF) ||
    (cp >= 0x1F900 && cp <= 0x1F9FF) ||
    (cp >= 0x1FA70 && cp <= 0x1FAFF) ||
    (cp >= 0x20000 && cp <= 0x3FFFD)
  )
}

///|
fn Editor::line_top(self : Editor, line : Int32) -> Double {
  // From the height tree, so lines folded away take no room.
  @model.height_at_line(@model.get_line(self.doc(), line))
}

///|
fn Editor::x_at(self : Editor, pos : @selection.Pos) -> Double {
  self.column_and_width(pos).0.to_double() * self.metrics.char_width
}

///|
/// The layout of one line: it does not wrap.
priv struct FlatLine {
  top : Double
  length : Int32
}

///|
impl @commands.LineLayout for FlatLine with fn char_top(self, _) {
  self.top
}

///|
impl @commands.LineLayout for FlatLine with fn wrapped_extent(self, _) {
  (0, self.length)
}

///|
pub impl @commands.CommandHost for Editor with fn doc(self) {
  self.session.doc
}

///|
pub impl @commands.CommandHost for Editor with fn line_wrapping(_) {
  false
}

///|
/// Word characters are CodeMirror's basic ones (a mode's `wordChars` helper
/// is not consulted).
pub impl @commands.CommandHost for Editor with fn word_char(_, _) {
  @commands.is_word_char_basic
}

///|
pub impl @commands.CommandHost for Editor with fn cursor_box(self, pos) {
  let x = self.x_at(pos)
  let top = self.line_top(pos.line)
  @commands.Coords::new(x, x, top, top + self.metrics.line_height)
}

///|
pub impl @commands.CommandHost for Editor with fn char_box(self, pos) {
  let (start, width) = self.column_and_width(pos)
  let top = self.line_top(pos.line)
  @commands.Coords::new(
    start.to_double() * self.metrics.char_width,
    (start + width).to_double() * self.metrics.char_width,
    top,
    top + self.metrics.line_height,
  )
}

///|
/// The position nearest a point, as upstream's `coordsChar`: the line under
/// `y` (above or below the document, a position outside it), then in it the
/// first character whose box ends after `x`. Inside that box, the nearer
/// side wins (the boundary before the character sticks to it, the one after
/// to the character). A point on the boundary itself belongs to the side
/// before it, as in the browser, whose character boxes start a fraction
/// past the positions it reports for the cursor: it sticks backwards,
/// except at the start of the line.
pub impl @commands.CommandHost for Editor with fn hit_test(self, x, y) {
  let doc = self.doc()
  let first = doc.first_line()
  let last = doc.last_line()
  // Above or below the document: outside, as upstream's coordsChar says.
  if y < 0.0 {
    return @selection.Pos::measured(first, 0, None, -1, -1.0)
  }
  if y >= doc.height() {
    let len = doc.get_line(last).unwrap_or("").length()
    return @selection.Pos::measured(last, len, None, 1, 1.0)
  }
  // Through the height tree, so lines folded away take no room; then
  // along the visual line's pieces.
  let line = @model.line_at_height(doc, y)
  guard doc.get_line_handle(line) is Some(handle) else {
    return @selection.Pos::measured(line, 0, Some(After), 0, x)
  }
  let tab = self.tab_width()
  let w = self.metrics.char_width
  let (placed, _) = self.layout_line_obj(handle)
  let mut end = @selection.Pos::new(line, 0)
  let mut end_col = 0
  for p in placed {
    match p {
      Run(line~, from~, to~, col~) => {
        let text = doc.get_line(line).unwrap_or("")
        let mut col = col
        for i in from..<to {
          let cells = cell_width(text, i, col, tab)
          if cells > 0 {
            let left = col.to_double() * w
            let right = (col + cells).to_double() * w
            if x < right {
              if left < x {
                // Inside the box: the nearer side, with the offset from it.
                return if x - left < right - x {
                  @selection.Pos::measured(line, i, Some(After), 0, x - left)
                } else {
                  @selection.Pos::measured(
                    line,
                    // (Not past the run, into a collapsed range.)
                    next_boundary(text, i).min(to),
                    Some(Before),
                    0,
                    x - right,
                  )
                }
              }
              // On (or before) the box's start: the boundary before it.
              let sticky : @selection.Sticky = if i == 0 {
                After
              } else {
                Before
              }
              return @selection.Pos::measured(
                line,
                i,
                Some(sticky),
                0,
                x - left,
              )
            }
          }
          col += cells
        }
        end = @selection.Pos::new(line, to)
        end_col = col
      }
      Widget(marker~, col~, cells~, ..) => {
        let left = col.to_double() * w
        let right = (col + cells).to_double() * w
        // On a replacement: the nearer end of the range it stands for.
        if x < right && cells > 0 {
          match marker.find() {
            Some((from, to)) =>
              return if x - left < right - x {
                @selection.Pos::measured(
                  from.line,
                  from.ch,
                  Some(Before),
                  0,
                  x - left,
                )
              } else {
                @selection.Pos::measured(
                  to.line,
                  to.ch,
                  Some(After),
                  0,
                  x - right,
                )
              }
            None => ()
          }
        }
        end_col = col + cells
      }
    }
  }
  // Past the end: before it, except on an empty line (the start sticks
  // forwards, as upstream checks first).
  let empty = end.ch == 0 && end_col == 0
  @selection.Pos::measured(
    end.line,
    end.ch,
    Some(if empty { After } else { Before }),
    0,
    x - end_col.to_double() * w,
  )
}

///|
/// The boundary after the character at `i`: past a surrogate pair and any
/// extending characters that follow.
fn next_boundary(text : String, i : Int32) -> Int32 {
  let mut j = i + 1
  if j < text.length() &&
    text.code_unit_at(i).is_leading_surrogate() &&
    text.code_unit_at(j).is_trailing_surrogate() {
    j += 1
  }
  @commands.skip_extending_chars(text, j, 1)
}

///|
pub impl @commands.CommandHost for Editor with fn page_height(self) {
  self.viewport_height
}

///|
pub impl @commands.CommandHost for Editor with fn text_height(self) {
  self.metrics.line_height
}

///|
/// Page motion scrolls the viewport along with the cursor.
pub impl @commands.CommandHost for Editor with fn scroll_by(self, dy) {
  // In an operation, after what it asked before (upstream's addToScrollTop).
  if self.ops.active() {
    self.ops.scroll_requests.push(By(dy))
  } else {
    self.apply_scroll(self.scroll_top() + dy, self.scroll_left())
  }
}

///|
pub impl @commands.CommandHost for Editor with fn layout_line(self, line) {
  let layout : FlatLine = {
    top: self.line_top(@model.line_no_(line)),
    length: line.text.length(),
  }
  layout
}

///|
/// Past the end of any line.
pub impl @commands.CommandHost for Editor with fn line_right_edge(_) {
  1.0e15
}

///|
pub impl @commands.CommandHost for Editor with fn run_op(self, f) {
  self.ops.run(f)
}

///|
pub impl @commands.CommandHost for Editor with fn shift_held(self) {
  self.ops.shift
}

///|
pub impl @commands.CommandHost for Editor with fn rtl_move_visually(_) {
  false
}

///|
pub impl @commands.CommandHost for Editor with fn ensure_cursor_visible(self) {
  if self.ops.active() {
    self.ops.show_cursor()
  } else {
    let cur = self.doc().get_cursor()
    self.scroll_into_view(cur, cur)
  }
}

///|
/// The tab width the layout uses (a nonpositive one counts as 8).
pub impl @commands.CommandHost for Editor with fn tab_size(self) {
  self.tab_width()
}

///|
pub impl @commands.CommandHost for Editor with fn indent_selection(self, how) {
  @model.indent_selection(self.doc(), how, () => self.indent_options(), () => {
    self.highlight_config()
  })
}

///|
pub impl @commands.CommandHost for Editor with fn indent_line(
  self,
  n,
  aggressive,
) {
  let how : @model.IndentHow = if self.options.smart_indent {
    Smart
  } else {
    Prev
  }
  ignore(
    @model.indent_line(
      self.doc(),
      n,
      how,
      () => self.indent_options(),
      self.highlight_config(),
      aggressive~,
    ),
  )
}

///|
pub impl @commands.CommandHost for Editor with fn toggle_overwrite(self) {
  self.overwrite = !self.overwrite
}

///|
pub impl @commands.CommandHost for Editor with fn exec_command(self, name) {
  Editor::exec_command(self, name)
}

///|
/// The layout's cell column where `pos` is (upstream's countColumn, over
/// the layout's cells: a surrogate pair takes one cell, an extending
/// character none). Past the line's end, each unit counts one cell.
pub fn Editor::column_at(self : Editor, pos : @selection.Pos) -> Int32 {
  let text = self.doc().get_line(pos.line).unwrap_or("")
  let len = text.length()
  column_at(text, pos.ch.min(len), self.tab_width()) + (pos.ch - len).max(0)
}

///|
/// The offset in line `line` where cell column `col` starts (upstream's
/// findColumn, over the layout's cells): within a tab, after it; never
/// inside a surrogate pair or before an extending character; past the
/// line's end, the end.
pub fn Editor::ch_at_column(self : Editor, line : Int32, col : Int32) -> Int32 {
  let text = self.doc().get_line(line).unwrap_or("")
  let tab = self.tab_width()
  let mut at = 0
  for i in 0..<text.length() {
    let cells = cell_width(text, i, at, tab)
    if at >= col && cells > 0 {
      return i
    }
    at += cells
  }
  text.length()
}
