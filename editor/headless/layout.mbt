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
/// Where `pos` (clipped to the document) is on its visual line: the cell
/// column, and the cells of what is there (the character, or a collapsed
/// range's replacement at the range's start; nothing inside a collapsed
/// range or at the visual line's end).
fn Editor::column_and_width(
  self : Editor,
  pos : @selection.Pos,
) -> (Int32, Int32) {
  let doc = self.doc()
  let pos = doc.clip_pos(pos)
  guard doc.get_line_handle(pos.line) is Some(handle) else { return (0, 0) }
  let tab = self.tab_width()
  let (placed, total) = self.layout_line_obj(handle)
  for k, p in placed {
    match p {
      Run(line~, from~, to~, col~) if line == pos.line &&
        pos.ch >= from &&
        pos.ch <= to => {
        let text = doc.get_line(line).unwrap_or("")
        let mut c = col
        for i in from..<pos.ch {
          c += cell_width(text, i, c, tab)
        }
        let width = if pos.ch < to {
          cell_width(text, pos.ch, c, tab)
        } else {
          // At a collapsed range's start: its replacement.
          match placed.get(k + 1) {
            Some(Widget(cells~, ..)) => cells
            _ => 0
          }
        }
        return (c, width)
      }
      Widget(marker~, col~, ..) =>
        match marker.find() {
          Some((from, to)) if @selection.cmp(from, pos) < 0 &&
            @selection.cmp(pos, to) < 0 => return (col, 0)
          _ => ()
        }
      _ => ()
    }
  }
  (total, 0)
}
