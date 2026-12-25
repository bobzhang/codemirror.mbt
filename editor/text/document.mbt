///|
/// A standalone, zero-based line document. Columns count UTF-16 code units.
struct Document {
  lines : Array[String]
  // Zero means independent storage. Otherwise track the largest visible
  // source string a slice may retain, in UTF-16 units.
  backing : Array[Int32]
  mut selection : @selection.Range
  history : @deque.Deque[HistoryEntry?]
  mut applied_edits : Int32
  undo_depth : Int32
}

///|
fn Document::line_is_compact(self : Document, index : Int32) -> Bool {
  self.backing[index] == 0
}

///|
fn Document::retained_slice(
  self : Document,
  index : Int32,
  start : Int32,
  end : Int32,
  kept : Int32,
  added : Int32,
) -> (String, Int32) {
  if start == end {
    return ("", 0)
  }
  let line = self.lines[index]
  let slice = line.unsafe_view(start~, end~)
  if self.undo_depth <= 0 {
    return (slice.to_owned(), 0)
  }
  let backing = self.backing[index]
  let largest = line.length().max(backing)
  // Keep balanced slices cheap. Detach small survivors so that one short
  // line cannot pin a large allocation after its neighbours are edited.
  // Division avoids overflow when comparing largest > 4 * kept.
  if (largest - 1) / 4 >= kept || (backing > 0 && kept < added) {
    (history_slice(line, start, end), 0)
  } else if end - start == line.length() {
    (line, backing)
  } else {
    (slice.to_owned(), largest)
  }
}

///|
/// Keep the 200 most recent edits.
#alias(new, pending_deprecated="Use `Document(...)` instead")
pub fn Document::Document(text : String) -> Document {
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
      Array::make(lines.length(), text.length())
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
  // Only count both survivors together when they stay in the same line.
  let together = from.line == to.line && inserted.length() == 1
  let (left, prefix) = self.retained_slice(
    from.line,
    0,
    from.ch,
    if together {
      from.ch + suffix_length
    } else {
      from.ch
    },
    inserted[0].length(),
  )
  let (tail, suffix) = self.retained_slice(
    to.line,
    to.ch,
    right.length(),
    if together {
      from.ch + suffix_length
    } else {
      suffix_length
    },
    inserted[inserted.length() - 1].length(),
  )
  let (first, last) = @line_text.replacement_edges(left, tail, inserted)
  let old_end = to.line + 1
  let new_end = from.line + inserted.length()
  if old_end != new_end {
    shift_tail(self.lines, old_end, new_end, "")
    if history {
      shift_tail(self.backing, old_end, new_end, 0)
    }
  }
  inserted.blit_to(self.lines, dst_offset=from.line)
  self.lines[from.line] = first
  self.lines[new_end - 1] = last
  if history {
    if inserted.length() == 1 {
      self.backing[from.line] = prefix.max(suffix)
    } else {
      self.backing[from.line] = prefix
      for i in (from.line + 1)..<(new_end - 1) {
        self.backing[i] = 0
      }
      self.backing[new_end - 1] = suffix
    }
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
