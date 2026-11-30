///|
/// A standalone, zero-based line document. Columns count UTF-16 code units.
pub struct Document {
  priv lines : Array[String]
  // Only borrowed or oversized lines carry metadata. A detached line uses None.
  priv backing : Array[LineBacking?]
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
fn Document::line_is_compact(self : Document, index : Int32) -> Bool {
  self.backing[index] is None
}

///|
fn Document::line_source(self : Document, index : Int32) -> LineBacking {
  if self.undo_depth > 0 && self.backing[index] is Some(source) {
    return source
  }
  { units: self.lines[index].length().to_int64(), external: false, }
}

///|
fn LineBacking::retain(
  self : LineBacking,
  kept : Int64,
  inserted : Int32,
) -> LineBacking? {
  if self.units > 2L * kept || (self.external && kept < inserted.to_int64()) {
    None
  } else {
    Some(self)
  }
}

///|
fn Document::retained_slice(
  self : Document,
  line : String,
  start : Int32,
  end : Int32,
  source : LineBacking?,
) -> String {
  if self.undo_depth > 0 && source is None {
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
      Array::make(
        lines.length(),
        Some({ units: text.length().to_int64(), external: true, }),
      )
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
  let (prefix, suffix) = if history {
    let a = self.line_source(from.line)
    let b = if from.line == to.line { a } else { self.line_source(to.line) }
    let first_length = inserted[0].length()
    let last_length = inserted[inserted.length() - 1].length()
    // Splitting and subsequently rejoining a line can keep both fragments
    // of one allocation. Decide whether to detach using their total length.
    if physical_equal(a, b) {
      let kept = from.ch.to_int64() + suffix_length.to_int64()
      let source = a.retain(kept, first_length.max(last_length))
      (source, source)
    } else {
      (
        a.retain(from.ch.to_int64(), first_length),
        b.retain(suffix_length.to_int64(), last_length),
      )
    }
  } else {
    (None, None)
  }
  let (first, last) = @line_text.replacement_edges(
    self.retained_slice(self.lines[from.line], 0, from.ch, prefix),
    self.retained_slice(right, to.ch, right.length(), suffix),
    inserted,
  )
  let old_end = to.line + 1
  let new_end = from.line + inserted.length()
  if old_end != new_end {
    shift_tail(self.lines, old_end, new_end, "")
    if history {
      shift_tail(self.backing, old_end, new_end, None)
    }
  }
  inserted.blit_to(self.lines, dst_offset=from.line)
  self.lines[from.line] = first
  self.lines[new_end - 1] = last
  if history {
    let left = if from.ch == 0 { None } else { prefix }
    let right = if suffix_length == 0 { None } else { suffix }
    if inserted.length() == 1 {
      self.backing[from.line] = composed_backing(
        first.length(),
        left,
        from.ch,
        right,
        suffix_length,
      )
    } else {
      self.backing[from.line] = composed_backing(
        first.length(),
        left,
        from.ch,
        None,
        0,
      )
      for i in (from.line + 1)..<(new_end - 1) {
        self.backing[i] = None
      }
      self.backing[new_end - 1] = composed_backing(
        last.length(),
        None,
        0,
        right,
        suffix_length,
      )
    }
  }
}

///|
fn composed_backing(
  length : Int32,
  left : LineBacking?,
  prefix : Int32,
  right : LineBacking?,
  suffix : Int32,
) -> LineBacking? {
  let (source, additional) = match (left, right) {
    (None, None) => return None
    (Some(a), None) => (a, length - prefix)
    (None, Some(b)) => (b, length - suffix)
    (Some(a), Some(b)) => {
      let source = if physical_equal(a, b) {
        a
      } else {
        { units: a.units + b.units, external: a.external || b.external, }
      }
      (source, length - prefix - suffix)
    }
  }
  let units = source.units + additional.to_int64()
  if !source.external && units == length.to_int64() {
    None
  } else if additional == 0 {
    Some(source)
  } else {
    Some({ units, external: source.external, })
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
