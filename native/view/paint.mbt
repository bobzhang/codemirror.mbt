// Painting: the view's visible lines as scene items, back to front: the
// background and gutter, the selection, line numbers and text (colored by
// token), the cursors, then the scroll bars.

///|
fn rect(x : Double, y : Double, w : Double, h : Double) -> @primitives.Rect {
  @primitives.Rect::new(x, y, w.max(0.0), h.max(0.0)).unwrap()
}

///|
/// A row shown: the visual line's first line and last (a fold joins lines
/// into one row), and its top, in view coordinates.
priv struct Shown {
  line : Int32
  end_line : Int32
  y : Double
}

///|
/// The lines in the viewport, top to bottom (lines folded away skipped).
fn EditorView::shown_lines(self : EditorView) -> Array[Shown] {
  let doc = self.ed.doc()
  let top = self.ed.scroll_top()
  let height = self.height
  let out = []
  let mut n = @model.line_at_height(doc, top)
  while n <= doc.last_line() {
    match doc.get_line_handle(n) {
      Some(handle) if !@model.line_is_hidden(doc, handle) => {
        let y = @model.height_at_line(handle) - top
        if y >= height {
          break
        }
        let end_line = @model.line_no_(@model.visual_line_end(handle))
        out.push({ line: n, end_line, y, })
        n = end_line + 1
      }
      _ => n += 1
    }
  }
  out
}

///|
/// A scene builder's refusal, raised out of painting.
priv suberror Refused {
  Refused(@scene.SceneBuilderError)
}

///|
fn[T] emit(r : Result[T, @scene.SceneBuilderError]) -> Unit raise Refused {
  match r {
    Ok(_) => ()
    Err(e) => raise Refused(e)
  }
}

///|
/// Paint the view into `builder`, whose viewport is the view's.
pub fn EditorView::paint(
  self : EditorView,
  builder : @scene.SceneBuilder,
) -> Result[Unit, @scene.SceneBuilderError] {
  try self.paint_items(builder) catch {
    Refused(e) => Err(e)
  } noraise {
    _ => Ok(())
  }
}

///|
fn EditorView::paint_items(
  self : EditorView,
  builder : @scene.SceneBuilder,
) -> Unit raise Refused {
  ignore(self.sync_viewport())
  let doc = self.ed.doc()
  let theme = self.theme
  let height = self.height
  let top = self.ed.scroll_top()
  let left = self.text_left()
  let sx = self.ed.scroll_left()
  emit(builder.quad(rect(0.0, 0.0, self.width, height), theme.background))
  emit(
    builder.quad(
      rect(0.0, 0.0, self.gutter_width().min(self.width), height),
      theme.gutter,
    ),
  )
  let shown = self.shown_lines()
  guard shown.length() > 0 else { return }
  let first = shown[0].line
  let last = shown[shown.length() - 1].end_line
  // A span of document x, in the view: scrolled, and within the text area.
  let span = (x0 : Double, x1 : Double) => {
    let x0 = (left + x0 - sx).max(left)
    let x1 = (left + x1 - sx).min(self.width)
    if x1 > x0 {
      Some((x0, x1))
    } else {
      None
    }
  }
  // The selection, under the text: on each row from its start (or the left
  // edge) to its end (or one cell past the row's end, for the newline).
  for range in doc.list_selections() {
    let from = range.from()
    let to = range.to()
    if from == to || to.line < first || from.line > last {
      continue
    }
    for row in shown {
      match self.row_span(row, from, to, self.char_width) {
        Some((x0, x1)) =>
          match span(x0, x1) {
            Some((x0, x1)) =>
              emit(
                builder.quad(
                  rect(x0, row.y, x1 - x0, self.line_height),
                  theme.selection,
                ),
              )
            None => ()
          }
        None => ()
      }
    }
  }
  // Highlight what is shown (resuming where highlighting stopped).
  ignore(self.ed.session().highlight_to(last + 1))
  let tab = @commands.CommandHost::tab_size(self.ed)
  // The cells shown: from the scroll's to the view's right edge.
  let from_col = (sx / self.char_width).floor().to_int()
  let to_col = if self.width <= left {
    from_col
  } else {
    from_col + ((self.width - left) / self.char_width).ceil().to_int() + 1
  }
  // The cells of one text item: gpui.mbt draws at most 2048 points (with the
  // item's 4 points of slack and the builder's 2).
  let max_cells = ((2040.0 - 6.0) / self.char_width).floor().to_int().max(2)
  // Text stays right of the gutter, also a character partly scrolled out.
  let clip = builder.clip([
    rect(left, 0.0, (self.width - left).max(0.0), height),
  ])
  let clip = match clip {
    Ok(id) => Some(id)
    Err(e) => raise Refused(e)
  }
  for row in shown {
    let number = (row.line + 1).to_string()
    emit(
      builder.text(
        rect(
          0.0,
          row.y,
          self.gutter_width() - 8.0 - self.fold_column(),
          self.line_height,
        ),
        number,
        self.font_size,
        theme.line_number,
        Right,
        Center,
        number.length().to_double() * self.char_width,
        self.line_height,
        None,
        font_family=self.font_family,
      ),
    )
    // Its fold marker (upstream's foldgutter: open where a fold can start,
    // folded where one does).
    if self.fold_gutter {
      let marker = match self.ed.fold_mark(row.line) {
        CanFold => Some("\u{25BE}")
        Folded => Some("\u{25B8}")
        NoFold => None
      }
      match marker {
        Some(m) =>
          emit(
            builder.text(
              rect(
                self.gutter_width() - self.fold_column(),
                row.y,
                self.fold_column(),
                self.line_height,
              ),
              m,
              self.font_size,
              theme.line_number,
              Center,
              Center,
              self.char_width,
              self.line_height,
              None,
              font_family=self.font_family,
            ),
          )
        None => ()
      }
    }
    // The visual line: the text of the lines it shows, and the
    // replacements of the ranges folded in it.
    for placed in self.ed.visual_layout(row.line) {
      match placed {
        Run(line~, from~, to~, col~) => {
          let text = doc.get_line(line).unwrap_or("")
          for
            piece in line_pieces(
              text, from, to, col, tab, from_col, to_col, max_cells,
            ) {
            // (At least a cell: a piece of marks alone has none.)
            let w = piece.cells.max(1).to_double() * self.char_width
            emit(
              builder.text(
                rect(
                  left + piece.col.to_double() * self.char_width - sx,
                  row.y,
                  w + 4.0,
                  self.line_height,
                ),
                piece.text,
                self.font_size,
                theme.text,
                Left,
                Center,
                w,
                self.line_height,
                clip,
                font_family=self.font_family,
                color_runs=self.color_runs(line, piece),
              ),
            )
          }
        }
        Widget(text~, col~, cells~, ..) => {
          if text == "" || col + cells <= from_col || col >= to_col {
            continue
          }
          // As upstream's CodeMirror-foldmarker: the replacement in its own
          // color, on a light box.
          let w = cells.max(1).to_double() * self.char_width
          match
            span(
              col.to_double() * self.char_width,
              col.to_double() * self.char_width + w,
            ) {
            Some((x0, x1)) =>
              emit(
                builder.quad(
                  rect(x0, row.y + 2.0, x1 - x0, self.line_height - 4.0),
                  theme.fold_box,
                ),
              )
            None => ()
          }
          // (In pieces, as text: tabs, clipping and gpui.mbt's limits.)
          for
            piece in line_pieces(
              text,
              0,
              text.length(),
              col,
              tab,
              from_col,
              to_col,
              max_cells,
            ) {
            let pw = piece.cells.max(1).to_double() * self.char_width
            emit(
              builder.text(
                rect(
                  left + piece.col.to_double() * self.char_width - sx,
                  row.y,
                  pw + 4.0,
                  self.line_height,
                ),
                piece.text,
                self.font_size,
                theme.fold,
                Left,
                Center,
                pw,
                self.line_height,
                clip,
                font_family=self.font_family,
              ),
            )
          }
        }
      }
    }
  }
  // The input method's composed text, underlined.
  match self.ed.composing_range() {
    Some((from, to)) =>
      for row in shown {
        guard self.row_span(row, from, to, 0.0) is Some((x0, x1)) else {
          continue
        }
        match span(x0, x1) {
          Some((x0, x1)) =>
            emit(
              builder.quad(
                rect(x0, row.y + self.line_height - 3.0, x1 - x0, 1.0),
                theme.text,
              ),
            )
          None => ()
        }
      }
    None => ()
  }
  // The cursors.
  for range in doc.list_selections() {
    let box = @commands.CommandHost::cursor_box(self.ed, range.head)
    let y = box.top - top
    let x = left + box.left - sx
    if y + self.line_height <= 0.0 || y >= height || x < left || x >= self.width {
      continue
    }
    emit(
      builder.quad(rect(x, y + 2.0, 2.0, self.line_height - 4.0), theme.cursor),
    )
  }
  // The scroll bars, over everything.
  self.paint_bars(builder)
}

///|
/// The x of `pos` from the left of the text.
fn EditorView::x_at(self : EditorView, pos : @selection.Pos) -> Double {
  @commands.CommandHost::cursor_box(self.ed, pos).left
}

///|
/// The color runs of a line's tokens within a piece of it.
fn EditorView::color_runs(
  self : EditorView,
  line : Int32,
  piece : DrawnPiece,
) -> Array[@scene.TextColorRun] {
  let runs : Array[@scene.TextColorRun] = []
  guard self.ed.session().line_spans(line) is Some(spans) else { return runs }
  for span in spans {
    guard span.style is Some(style) else { continue }
    guard (self.theme.token)(style) is Some(color) else { continue }
    // Clipped to the piece (and to what is drawn of it).
    let from = span.start.max(piece.from)
    let to = span.end.min(piece.to)
    if to <= from {
      continue
    }
    let start = piece.map[from - piece.from]
    let end = piece.map[to - piece.from]
    if end > start {
      // gpui.mbt's SceneSnapshot rejects text items with more than 1024 color runs.
      if runs.length() >= 1024 {
        break
      }
      runs.push({ start, end, color, })
    }
  }
  runs
}

///|
/// A piece of a line drawn as one text item, starting at cell column `col`
/// and `cells` wide: the UTF-16 range `from` to `to` of the line, as `text`
/// (tabs as spaces), with `map[k]` the offset in `text` of the line's offset
/// `from + k` (and one entry for `to`).
priv struct Piece {
  col : Int32
  mut cells : Int32
  from : Int32
  mut to : Int32
  text : StringBuilder
  map : Array[Int32]
  /// The UTF-16 length and UTF-8 size of `text` so far.
  mut drawn : Int32
  mut bytes : Int32
}

///|
/// The text drawn for a line from `start` to `end` (placed at cell
/// `start_col` of its visual line), in pieces that land on the layout's
/// cells: tabs as spaces to the next stop, and each wide character (which a
/// font draws at its own width) a piece of its own, at its column. Only the
/// cells from `from_col` to `to_col` are drawn (a character partly in them
/// whole), and a piece is at most `max_cells` wide and 4000 UTF-8 bytes
/// long, as gpui.mbt draws them.
fn line_pieces(
  text : String,
  start : Int32,
  end : Int32,
  start_col : Int32,
  tab : Int32,
  from_col : Int32,
  to_col : Int32,
  max_cells : Int32,
) -> Array[DrawnPiece] {
  let pieces : Array[Piece] = []
  if to_col <= from_col {
    return []
  }
  let mut cur : Piece? = None
  let mut wide_open = false
  let mut col = start_col
  for i in start..<end {
    let unit = text.code_unit_at(i)
    let cells = @headless.cell_width(text, i, col, tab)
    if col >= to_col && cells > 0 {
      break
    }
    // Left of the view (with the marks on it): not drawn.
    // (A mark at the line's start is drawn when the line is not scrolled.)
    if (cells > 0 && col + cells <= from_col) ||
      (cells == 0 && cur is None && (from_col > 0 || col > 0 || i > 0)) {
      col += cells
      continue
    }
    let paired = unit.is_leading_surrogate() &&
      i + 1 < end &&
      text.code_unit_at(i + 1).is_trailing_surrogate()
    // What the unit adds: a tab its spaces (up to the view's edge), a
    // surrogate pair four bytes on its first half.
    let spaces = if unit == '\t' {
      cells.min(to_col - col).min(max_cells).min(4000)
    } else {
      0
    }
    let bytes = if unit == '\t' {
      spaces
    } else if paired {
      4
    } else if unit.is_trailing_surrogate() &&
      i > start &&
      text.code_unit_at(i - 1).is_leading_surrogate() {
      0
    } else if unit.to_int() < 0x80 {
      1
    } else if unit.to_int() < 0x800 {
      2
    } else {
      3
    }
    let wide = unit != '\t' && cells == 2
    let fresh = match cur {
      None => true
      Some(p) =>
        // (Marks at a line's start stay with the wide character after.)
        (wide && p.cells > 0) ||
        (wide_open && cells > 0) ||
        (
          cells > 0 &&
          (
            p.bytes + bytes > 4000 ||
            p.cells + (if spaces > 0 { spaces } else { cells }) > max_cells
          )
        )
    }
    let piece = if fresh {
      let p : Piece = {
        col,
        cells: 0,
        from: i,
        to: i,
        text: StringBuilder(),
        map: [],
        drawn: 0,
        bytes: 0,
      }
      pieces.push(p)
      cur = Some(p)
      wide_open = wide
      p
    } else {
      if wide {
        wide_open = true
      }
      cur.unwrap()
    }
    piece.map.push(piece.drawn)
    piece.to = i + 1
    col += cells
    // Marks past the byte budget are dropped.
    if !fresh && cells == 0 && piece.bytes + bytes > 4000 {
      continue
    }
    if unit == '\t' {
      for _ in 0..<spaces {
        piece.text.write_char(' ')
      }
      piece.drawn += spaces
      piece.cells += spaces
    } else {
      piece.text.write_string(text.unsafe_view(start=i, end=i + 1).to_owned())
      piece.drawn += 1
      piece.cells += cells
    }
    piece.bytes += bytes
  }
  pieces.map(p => {
    p.map.push(p.drawn)
    {
      col: p.col,
      cells: p.cells,
      from: p.from,
      to: p.to,
      text: p.text.to_string(),
      map: p.map,
    }
  })
}

///|
/// A finished piece (see `Piece`).
priv struct DrawnPiece {
  col : Int32
  cells : Int32
  from : Int32
  to : Int32
  text : String
  map : Array[Int32]
}

///|
/// The part of `row` that `from` to `to` covers, in document x: from
/// `from` (or the row's start) to `to` (or the row's end, plus `past_end`).
/// None when the range does not reach the row.
fn EditorView::row_span(
  self : EditorView,
  row : Shown,
  from : @selection.Pos,
  to : @selection.Pos,
  past_end : Double,
) -> (Double, Double)? {
  if to.line < row.line || from.line > row.end_line {
    return None
  }
  let x0 = if from.line >= row.line { self.x_at(from) } else { 0.0 }
  let x1 = if to.line <= row.end_line {
    self.x_at(to)
  } else {
    let len = self.ed.doc().get_line(row.end_line).unwrap_or("").length()
    self.x_at(@selection.Pos::new(row.end_line, len)) + past_end
  }
  Some((x0, x1))
}
