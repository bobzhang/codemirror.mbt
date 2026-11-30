///|
priv struct HistoryEntry {
  edit : @selection.Replacement
  removed : Array[String]
  inserted : Array[String]
  before : @selection.Range
  after : @selection.Range
}

///|
fn Document::snapshot_lines(
  self : Document,
  from : @selection.Pos,
  to : @selection.Pos,
) -> Array[String] {
  self.lines[from.line:to.line + 1].mapi((i, line) => {
    let n = from.line + i
    let start = if n == from.line { from.ch } else { 0 }
    let end = if n == to.line { to.ch } else { line.text.length() }
    if line.owned && start == 0 && end == line.text.length() {
      line.text
    } else {
      history_slice(line.text, start, end)
    }
  })
}

///|
#cfg(target="native")
fn history_slice(line : String, start : Int32, end : Int32) -> String {
  line.unsafe_view(start~, end~).to_owned()
}

///|
// Wasm-GC can use host JS strings. Copy through owned UTF-16 storage even
// when the entire visible string is a slice supplied by its caller.
#cfg(target="wasm-gc")
fn history_slice(line : String, start : Int32, end : Int32) -> String {
  let count = end - start
  let bytes = FixedArray::make(count * 2, b'\x00')
  bytes.blit_from_string(0, line, start, count)
  bytes.unsafe_reinterpret_as_bytes().to_unchecked_string()
}

///|
// JS substrings can retain their entire source. Materialize bounded blocks
// directly from UTF-16 units, preserving isolated surrogates from JS callers.
#cfg(target="js")
fn history_slice(line : String, start : Int32, end : Int32) -> String {
  let result = StringBuilder()
  for i = start; i < end; {
    let count = (end - i).min(4096)
    let units = FixedArray::makei(count, k => line[i + k])
    result.write_string(string_from_units(units))
    continue i + count
  }
  result.to_string()
}

///|
#cfg(target="js")
extern "js" fn string_from_units(units : FixedArray[UInt16]) -> String =
  #| units => String.fromCharCode(...units)

///|
// Positions are immutable. A range's vertical movement goal can change even
// after a caller has obtained it from selection().
fn copy_range(range : @selection.Range) -> @selection.Range {
  let copy = @selection.Range::new(range.anchor, range.head)
  if range.goal_column is Some(column) {
    copy.set_goal_column(column)
  }
  copy
}

///|
fn Document::record_edit(self : Document, entry : HistoryEntry) -> Unit {
  // The deque retains references in vacated slots. Clear just the edits
  // being discarded before removing them from its logical range.
  for i in self.applied_edits..<self.history.length() {
    self.history[i] = None
  }
  self.history.truncate(self.applied_edits)
  if self.history.length() == self.undo_depth {
    self.history[0] = None
    self.history.pop_front() |> ignore
  }
  self.history.push_back(Some(entry))
  self.applied_edits = self.history.length()
}

///|
/// Undo one replacement and restore its preceding selection. An empty history
/// leaves the document and selection as they are.
///
/// ```mbt check
/// test {
///   let doc = @text.Document::new("abc")
///   doc.set_selection(@selection.Pos::new(0, 2), head=@selection.Pos::new(0, 1))
///   doc.replace_selection("😀")
///   doc.undo()
///   assert_eq(doc.get_selection(), "b")
///   assert_eq(doc.selection().anchor.ch, 2)
/// }
/// ```
pub fn Document::undo(self : Document) -> Unit {
  guard self.applied_edits > 0 else { return }
  let entry = self.history[self.applied_edits - 1].unwrap()
  self.splice_lines(entry.edit.from, entry.edit.end, entry.removed)
  self.selection = copy_range(entry.before)
  self.applied_edits -= 1
}

///|
/// Reapply one undone replacement and restore its resulting selection. A new
/// edit discards the redo history. Moving the selection preserves it.
///
/// ```mbt check
/// test {
///   let doc = @text.Document::new("")
///   doc.replace_selection("😀")
///   doc.undo()
///   doc.redo()
///   assert_eq(doc.get_value(), "😀")
///   assert_eq(doc.selection().head.ch, 2)
/// }
/// ```
pub fn Document::redo(self : Document) -> Unit {
  guard self.applied_edits < self.history.length() else { return }
  let entry = self.history[self.applied_edits].unwrap()
  self.splice_lines(entry.edit.from, entry.edit.to, entry.inserted)
  self.selection = copy_range(entry.after)
  self.applied_edits += 1
}
