///|
/// A standalone, zero-based line document. Columns count UTF-16 code units.
pub struct Document {
  priv lines : Array[String]
  priv backing : Array[LineBacking]
  priv mut selection : @selection.Range
  priv history : @deque.Deque[HistoryEntry?]
  priv mut applied_edits : Int32
  priv undo_depth : Int32
}

///|
priv struct LineBacking {
  units : Int64
  // An external string may itself be a substring of an unknown host string.
  external : Bool
}

///|
fn LineBacking::owned(length : Int32) -> LineBacking {
  { units: length.to_int64(), external: false, }
}

///|
fn Document::line_is_compact(self : Document, index : Int32) -> Bool {
  let backing = self.backing[index]
  !backing.external && backing.units == self.lines[index].length().to_int64()
}

///|
// If keeping a small part would pin more than twice its size, detach that
// part before appending any inserted text. A new paste is already detached.
fn Document::retained_source(
  self : Document,
  index : Int32,
  kept : Int32,
  inserted : Int32,
) -> LineBacking? {
  if kept == 0 || self.undo_depth <= 0 {
    return Some(LineBacking::owned(0))
  }
  let source = self.backing[index]
  // A smaller borrowed edge can be detached within the cost of the insertion.
  if source.units > 2L * kept.to_int64() || (source.external && kept < inserted) {
    None
  } else {
    Some(source)
  }
}

///|
fn retained_slice(
  line : String,
  start : Int32,
  end : Int32,
  source : LineBacking?,
) -> String {
  if source is None {
    history_slice(line, start, end)
  } else {
    line.unsafe_view(start~, end~).to_owned()
  }
}

///|
/// Keep the 200 most recent edits.
pub fn Document::new(text : String) -> Document {
  Document::with_undo_depth(text, 200)
}

///|
/// Create a document that retains up to `undo_depth` edits. A nonpositive
/// depth disables history.
///
/// ```mbt check
/// test {
///   let doc = @text.Document::with_undo_depth("", 1)
///   doc.replace_selection("a")
///   doc.replace_selection("b")
///   doc.undo()
///   doc.undo()
///   assert_eq(doc.get_value(), "a")
/// }
/// ```
pub fn Document::with_undo_depth(text : String, undo_depth : Int32) -> Document {
  let start = @selection.Pos::new(0, 0)
  let lines = split_lines(text)
  {
    lines,
    backing: if undo_depth > 0 {
      Array::make(lines.length(), {
        units: text.length().to_int64(),
        external: true,
      })
    } else {
      []
    },
    selection: @selection.Range::new(start, start),
    history: @deque.Deque([]),
    applied_edits: 0,
    undo_depth,
  }
}

///|
/// The current selection, initially a cursor at the start of the document.
pub fn Document::selection(self : Document) -> @selection.Range {
  self.selection
}

///|
/// Set the selection in anchor-to-head order. Omit the head to set a cursor.
/// Endpoints use the same scalar boundaries as text edits.
pub fn Document::set_selection(
  self : Document,
  anchor : @selection.Pos,
  head? : @selection.Pos,
) -> Unit {
  let anchor = self.boundary(anchor)
  let head = match head {
    Some(pos) => self.boundary(pos)
    None => anchor
  }
  self.selection = @selection.Range::new(anchor, head)
}

///|
/// Read the selected text in document order. A cursor selects an empty string.
///
/// ```mbt check
/// test {
///   let doc = @text.Document::new("ab\ncd")
///   doc.set_selection(@selection.Pos::new(1, 1), head=@selection.Pos::new(0, 1))
///   assert_eq(doc.get_selection(line_sep="|"), "b|c")
/// }
/// ```
pub fn Document::get_selection(
  self : Document,
  line_sep~ : String = "\n",
) -> String {
  let range = self.selection
  self.get_range(range.from(), range.to(), line_sep~)
}

///|
/// Replace the selection and leave the cursor at the end of the inserted text.
/// At a cursor, this inserts text. An empty string deletes the selected text.
///
/// ```mbt check
/// test {
///   let doc = @text.Document::new("abc")
///   doc.set_selection(@selection.Pos::new(0, 1), head=@selection.Pos::new(0, 2))
///   doc.replace_selection("😀")
///   assert_eq(doc.get_value(), "a😀c")
///   assert_eq(doc.selection().head.ch, 3)
/// }
/// ```
pub fn Document::replace_selection(self : Document, text : String) -> Unit {
  let range = self.selection
  self.replace_range(text, range.anchor, to=range.head)
}

///|
pub fn Document::line_count(self : Document) -> Int32 {
  self.lines.length()
}

///|
pub fn Document::get_line(self : Document, line : Int32) -> String? {
  self.lines.get(line)
}

///|
pub fn Document::get_value(
  self : Document,
  line_sep~ : String = "\n",
) -> String {
  self.lines.join(line_sep)
}

///|
/// Text operations snap an offset inside a surrogate pair to the start of the
/// scalar so all returned strings remain well formed.
fn Document::boundary(self : Document, pos : @selection.Pos) -> @selection.Pos {
  let pos = pos.clip(self.lines)
  let line = self.lines[pos.line]
  if pos.ch > 0 &&
    pos.ch < line.length() &&
    line[pos.ch].is_trailing_surrogate() &&
    line[pos.ch - 1].is_leading_surrogate() {
    @selection.Pos::new(pos.line, pos.ch - 1)
  } else {
    pos
  }
}

///|
/// Read a half-open range. An empty or reversed range yields an empty string.
pub fn Document::get_range(
  self : Document,
  from : @selection.Pos,
  to : @selection.Pos,
  line_sep~ : String = "\n",
) -> String {
  let from = self.boundary(from)
  let to = self.boundary(to)
  if @selection.cmp(from, to) >= 0 {
    return ""
  }
  let lines = self.lines[from.line:to.line + 1].to_owned()
  @line_text.range_text(lines, from, to, slice_text).join(line_sep)
}

///|
/// Replace a half-open range. Omit the end to insert at a position. Endpoints
/// are clipped to the document and ordered before applying the edit.
pub fn Document::replace_range(
  self : Document,
  text : String,
  from : @selection.Pos,
  to? : @selection.Pos,
) -> Unit {
  let a = self.boundary(from)
  let b = match to {
    None => a
    Some(pos) => self.boundary(pos)
  }
  if text.is_empty() && a == b {
    return
  }
  let inserted = if self.undo_depth > 0 {
    split_lines(text, slice=history_slice)
  } else {
    split_lines(text)
  }
  let edit = @selection.Replacement::new(a, b, inserted)
  let removed = if self.undo_depth > 0 {
    Some(if a == b { [""] } else { self.snapshot_lines(edit.from, edit.to) })
  } else {
    None
  }
  let before = self.selection
  self.splice_lines(edit.from, edit.to, inserted)
  self.set_selection(
    edit.map_pos(before.anchor),
    head=edit.map_pos(before.head),
  )
  if removed is Some(removed) {
    self.record_edit({
      edit,
      removed,
      inserted,
      before: copy_range(before),
      after: copy_range(self.selection),
    })
  }
}

///|
// History replays exact code-unit offsets, including a seam that can join
// two raw JS surrogate halves. Public edits validate their endpoints first.
fn Document::splice_lines(
  self : Document,
  from : @selection.Pos,
  to : @selection.Pos,
  inserted : ArrayView[String],
) -> Unit {
  let history = self.undo_depth > 0
  let right = self.lines[to.line]
  let suffix_length = right.length() - to.ch
  // When both fragments stay on one line they share one source allocation.
  let shared = from.line == to.line && inserted.length() == 1
  let kept = if shared { from.ch + suffix_length } else { from.ch }
  let prefix = self.retained_source(from.line, kept, inserted[0].length())
  let suffix = if shared {
    prefix
  } else {
    self.retained_source(
      to.line,
      suffix_length,
      inserted[inserted.length() - 1].length(),
    )
  }
  let (first, last) = @line_text.replacement_edges(
    retained_slice(self.lines[from.line], 0, from.ch, prefix),
    retained_slice(right, to.ch, right.length(), suffix),
    inserted,
  )
  let old_end = to.line + 1
  let new_end = from.line + inserted.length()
  if old_end != new_end {
    shift_tail(self.lines, old_end, new_end, "")
    if history {
      shift_tail(self.backing, old_end, new_end, LineBacking::owned(0))
    }
  }
  inserted.blit_to(self.lines, dst_offset=from.line)
  self.lines[from.line] = first
  self.lines[new_end - 1] = last
  if history {
    for i in 0..<inserted.length() {
      self.backing[from.line + i] = LineBacking::owned(inserted[i].length())
    }
    self.add_backing(from.line, prefix.unwrap_or(LineBacking::owned(kept)))
    if !shared {
      self.add_backing(
        new_end - 1,
        suffix.unwrap_or(LineBacking::owned(suffix_length)),
      )
    }
  }
}

///|
fn Document::add_backing(
  self : Document,
  index : Int32,
  source : LineBacking,
) -> Unit {
  let line = self.backing[index]
  self.backing[index] = {
    units: line.units + source.units,
    external: line.external || source.external,
  }
}

///|
fn[T] shift_tail(
  array : Array[T],
  old_end : Int32,
  new_end : Int32,
  blank : T,
) -> Unit {
  let size = array.length()
  let new_size = size - old_end + new_end
  for _ in size..<new_size {
    array.push(blank)
  }
  array[old_end:size].blit_to(array, dst_offset=new_end)
  // Truncation alone keeps removed references in the buffer.
  for i in new_size..<size {
    array[i] = blank
  }
  array.truncate(new_size)
}
