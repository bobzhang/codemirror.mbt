// The monospace layout of a visual line: the text of the lines it shows, in
// cells (tab stops counted across the visual line), and each collapsed
// range's replacement text (none: no room) where the range is.

///|
/// A piece of a visual line, placed at a cell column: a line's text between
/// two offsets, or a collapsed range's replacement, so many cells wide.
pub(all) enum Placed {
  Run(line~ : Int32, from~ : Int32, to~ : Int32, col~ : Int32)
  Widget(
    marker~ : @model.TextMarker,
    text~ : String,
    col~ : Int32,
    cells~ : Int32,
  )
}

///|
/// The visual line that line `line` is on, placed.
pub fn Editor::visual_layout(self : Editor, line : Int32) -> Array[Placed] {
  let doc = self.doc()
  guard doc.get_line_handle(line) is Some(handle) else { return [] }
  self.layout_line_obj(handle).0
}

///|
/// A visual line placed, and its width in cells.
fn Editor::layout_line_obj(
  self : Editor,
  line : @model.Line,
) -> (Array[Placed], Int32) {
  let tab = self.tab_width()
  let out = []
  let mut col = 0
  for piece in @model.visual_pieces(line) {
    match piece {
      Shown(l, from, to) => {
        out.push(Run(line=@model.line_no_(l), from~, to~, col~))
        for i in from..<to {
          col += cell_width(l.text, i, col, tab)
        }
      }
      Collapsed(marker) => {
        let text = marker.opts.replaced_text.unwrap_or("")
        let mut cells = 0
        for i in 0..<text.length() {
          cells += cell_width(text, i, col + cells, tab)
        }
        out.push(Widget(marker~, text~, col~, cells~))
        col += cells
      }
    }
  }
  (out, col)
}

///|
/// The cell column where `pos` is on its visual line: within the text run
/// that holds it; inside a collapsed range, where its replacement starts.
fn Editor::column_of(self : Editor, pos : @selection.Pos) -> Int32 {
  let doc = self.doc()
  guard doc.get_line_handle(pos.line) is Some(handle) else { return 0 }
  let tab = self.tab_width()
  let (placed, _) = self.layout_line_obj(handle)
  let mut fallback = 0
  for p in placed {
    match p {
      Run(line~, from~, to~, col~) if line == pos.line &&
        pos.ch >= from &&
        pos.ch <= to => {
        let text = doc.get_line(line).unwrap_or("")
        let mut c = col
        for i in from..<pos.ch {
          c += cell_width(text, i, c, tab)
        }
        return c
      }
      Widget(marker~, col~, ..) =>
        match marker.find() {
          Some((from, to)) if @selection.cmp(from, pos) < 0 &&
            @selection.cmp(pos, to) < 0 => return col
          _ => ()
        }
      _ => ()
    }
    fallback = match p {
      Run(col~, ..) | Widget(col~, ..) => col
    }
  }
  fallback
}

///|
/// The cells the character at `pos` takes, in its run (none at a line's
/// end or in a collapsed range).
fn Editor::cells_at(self : Editor, pos : @selection.Pos, col : Int32) -> Int32 {
  let text = self.doc().get_line(pos.line).unwrap_or("")
  if pos.ch >= 0 && pos.ch < text.length() {
    cell_width(text, pos.ch, col, self.tab_width())
  } else {
    0
  }
}
