///|
priv struct HistoryEntry {
  edit : @selection.Replacement
  removed : Array[String]
  inserted : Array[String]
  before : @selection.Range
  after : @selection.Range
}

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
  if self.applied_edits < self.history.length() {
    self.history.truncate(self.applied_edits)
    self.history.release_unused(placeholder=entry)
  }
  if self.history.length() == self.undo_depth {
    // At the limit, reuse the oldest slot on every subsequent edit.
    self.history.shrink_to_fit()
    self.history.pop_front() |> ignore
  }
  self.history.push_back(entry)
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
  let entry = self.history[self.applied_edits - 1]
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
  let entry = self.history[self.applied_edits]
  self.splice_lines(entry.edit.from, entry.edit.to, entry.inserted)
  self.selection = copy_range(entry.after)
  self.applied_edits += 1
}
