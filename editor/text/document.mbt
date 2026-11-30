///|
/// A standalone, zero-based line document. Columns count UTF-16 code units.
pub struct Document {
  priv lines : Array[String]
  // Upper bound on retained UTF-16 units for each line when history is
  // enabled. External strings may have unknown backing.
  priv backing : Array[Int64?]
  priv mut selection : @selection.Range
  priv history : @deque.Deque[HistoryEntry?]
  priv mut applied_edits : Int32
  priv undo_depth : Int32
}

///|
fn Document::line_is_compact(self : Document, index : Int32) -> Bool {
  self.backing[index] == Some(self.lines[index].length().to_int64())
}

///|
fn Document::set_composed_line(
  self : Document,
  index : Int32,
  text : String,
  inserted : String,
  prefix : Int64?,
  suffix : Int64?,
) -> Unit {
  self.lines[index] = text
  guard self.undo_depth > 0 else { return }
  let length = text.length().to_int64()
  if prefix is Some(a) && suffix is Some(b) {
    let backing = a + b + inserted.length().to_int64()
    // Compact geometrically, so successive small deletions cannot keep a
    // large source alive or force a full copy at every keystroke.
    if backing <= length * 2L {
      self.backing[index] = Some(backing)
      return
    }
  }
  self.lines[index] = history_slice(text, 0, text.length())
  self.backing[index] = Some(length)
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
      Array::make(lines.length(), None)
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
  let prefix = if !history || from.ch == 0 {
    Some(0L)
  } else {
    self.backing[from.line]
  }
  let suffix = if !history || to.ch == self.lines[to.line].length() {
    Some(0L)
  } else {
    self.backing[to.line]
  }
  let (first, last) = @line_text.replacement_edges(
    self.lines[from.line],
    from.ch,
    self.lines[to.line],
    to.ch,
    inserted,
    (s, a, b) => s.unsafe_view(start=a, end=b).to_owned(),
  )
  let old_end = to.line + 1
  let new_end = from.line + inserted.length()
  if old_end != new_end {
    shift_tail(self.lines, old_end, new_end, "")
    if history {
      shift_tail(self.backing, old_end, new_end, None)
    }
  }
  // Two slices of one old line can retain the same backing only once.
  let first_suffix = if inserted.length() > 1 ||
    (from.line == to.line && from.ch > 0) {
    Some(0L)
  } else {
    suffix
  }
  self.set_composed_line(from.line, first, inserted[0], prefix, first_suffix)
  if inserted.length() > 1 {
    for i in 1..<(inserted.length() - 1) {
      let text = inserted[i]
      self.lines[from.line + i] = text
      if history {
        self.backing[from.line + i] = Some(text.length().to_int64())
      }
    }
    self.set_composed_line(
      new_end - 1,
      last,
      inserted[inserted.length() - 1],
      Some(0L),
      suffix,
    )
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
