// Painting: the view's visible lines as scene items, back to front: the
// background and gutter, the selection, line numbers and text (colored by
// token), then the cursors.

///|
fn rect(x : Double, y : Double, w : Double, h : Double) -> @primitives.Rect {
  @primitives.Rect::new(x, y, w.max(0.0), h.max(0.0)).unwrap()
}

///|
/// A line shown: its number and its top, in view coordinates.
priv struct Shown {
  line : Int32
  y : Double
}

///|
/// The lines in the viewport, top to bottom (lines folded away skipped).
fn EditorView::shown_lines(self : EditorView) -> Array[Shown] {
  let doc = self.ed.doc()
  let top = self.ed.scroll_top()
  let height = self.ed.viewport_height()
  let out = []
  let mut n = @model.line_at_height(doc, top)
  while n <= doc.last_line() {
    match doc.get_line_handle(n) {
      Some(handle) if !@model.line_is_hidden(doc, handle) => {
        let y = @model.height_at_line(handle) - top
        if y >= height {
          break
        }
        out.push({ line: n, y, })
      }
      _ => ()
    }
    n += 1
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
  let doc = self.ed.doc()
  let theme = self.theme
  let height = self.ed.viewport_height()
  let top = self.ed.scroll_top()
  let left = self.text_left()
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
  let last = shown[shown.length() - 1].line
  // The selection, under the text: on each line from the start (or the left
  // edge) to the end (or one cell past the line's end, for the newline).
  for range in doc.list_selections() {
    let from = range.from()
    let to = range.to()
    if from == to || to.line < first || from.line > last {
      continue
    }
    for row in shown {
      if row.line < from.line || row.line > to.line {
        continue
      }
      let x0 = if row.line == from.line { self.x_at(from) } else { 0.0 }
      let x1 = if row.line == to.line {
        self.x_at(to)
      } else {
        let len = doc.get_line(row.line).unwrap_or("").length()
        self.x_at(@selection.Pos::new(row.line, len)) + self.char_width
      }
      let x0 = left + x0
      let x1 = (left + x1).min(self.width)
      if x1 > x0 {
        emit(
          builder.quad(
            rect(x0, row.y, x1 - x0, self.line_height),
            theme.selection,
          ),
        )
      }
    }
  }
  // Highlight what is shown (resuming where highlighting stopped).
  ignore(self.ed.session().highlight_to(last + 1))
  let tab = @commands.CommandHost::tab_size(self.ed)
  // Cells that fit right of the gutter: text past them is not drawn.
  let fit = if self.width <= left {
    0
  } else {
    ((self.width - left) / self.char_width).ceil().to_int() + 1
  }
  // And within the widest text item gpui.mbt draws (2048 points, with the
  // item's 4 points of slack and the builder's 2).
  let fit = fit.min(((2040.0 - 6.0) / self.char_width).floor().to_int())
  for row in shown {
    let number = (row.line + 1).to_string()
    emit(
      builder.text(
        rect(0.0, row.y, self.gutter_width() - 8.0, self.line_height),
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
    let line_text = doc.get_line(row.line).unwrap_or("")
    for piece in line_pieces(line_text, tab, fit) {
      let w = piece.cells.to_double() * self.char_width
      emit(
        builder.text(
          rect(
            left + piece.col.to_double() * self.char_width,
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
          None,
          font_family=self.font_family,
          color_runs=self.color_runs(row.line, piece),
        ),
      )
    }
  }
  // The input method's composed text, underlined.
  match self.ed.composing_range() {
    Some((from, to)) =>
      for row in shown {
        if row.line < from.line || row.line > to.line {
          continue
        }
        let x0 = if row.line == from.line { self.x_at(from) } else { 0.0 }
        let x1 = if row.line == to.line {
          self.x_at(to)
        } else {
          let len = doc.get_line(row.line).unwrap_or("").length()
          self.x_at(@selection.Pos::new(row.line, len))
        }
        let x0 = left + x0
        let x1 = (left + x1).min(self.width)
        if x1 > x0 {
          emit(
            builder.quad(
              rect(x0, row.y + self.line_height - 3.0, x1 - x0, 1.0),
              theme.text,
            ),
          )
        }
      }
    None => ()
  }
  // The cursors.
  for range in doc.list_selections() {
    let box = @commands.CommandHost::cursor_box(self.ed, range.head)
    let y = box.top - top
    let x = left + box.left
    if y + self.line_height <= 0.0 || y >= height || x >= self.width {
      continue
    }
    emit(
      builder.quad(rect(x, y + 2.0, 2.0, self.line_height - 4.0), theme.cursor),
    )
  }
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
/// The text drawn for a line, in pieces that land on the layout's cells:
/// tabs as spaces to the next stop, and each wide character (which a font
/// draws at its own width) a piece of its own, at its column; only the first
/// `fit` cells.
fn line_pieces(text : String, tab : Int32, fit : Int32) -> Array[DrawnPiece] {
  let pieces : Array[Piece] = []
  let mut cur : Piece? = None
  let mut wide_open = false
  let mut col = 0
  for i in 0..<text.length() {
    let unit = text.code_unit_at(i)
    let cells = @headless.cell_width(text, i, col, tab)
    // Stop at the cut (characters of no width stay with the one before).
    if col >= fit && cells > 0 {
      break
    }
    let wide = unit != '\t' && cells == 2
    // gpui.mbt draws at most 4096 UTF-8 bytes in an item: a run of
    // characters without width (marks) longer than that is cut.
    let bytes = if unit.to_int() < 0x80 {
      1
    } else if unit.to_int() < 0x800 || unit.is_surrogate() {
      2
    } else {
      3
    }
    match cur {
      Some(p) if p.bytes + bytes > 4000 => break
      _ => ()
    }
    // A wide character starts a piece, and so does what follows it.
    let piece = match cur {
      Some(p) if !wide && !(wide_open && cells > 0) => p
      _ => {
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
      }
    }
    piece.map.push(piece.drawn)
    if unit == '\t' {
      // A tab at the cut is drawn only up to it.
      let spaces = cells.min(fit - col)
      for _ in 0..<spaces {
        piece.text.write_char(' ')
      }
      piece.drawn += spaces
      piece.bytes += spaces
      piece.cells += spaces
    } else {
      piece.text.write_string(text.unsafe_view(start=i, end=i + 1).to_owned())
      piece.drawn += 1
      piece.bytes += bytes
      piece.cells += cells
    }
    piece.to = i + 1
    col += cells
  }
  pieces.map(p => {
    let drawn = p.text.to_string()
    p.map.push(drawn.length())
    {
      col: p.col,
      cells: p.cells,
      from: p.from,
      to: p.to,
      text: drawn,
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
