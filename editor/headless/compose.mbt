// Input-method composition, as upstream's TextareaInput: the text being
// composed is document text, inserted as it changes (origin "*compose", so
// one undo removes a whole composition) and marked "CodeMirror-composing"
// for display, until the input method commits or cancels it.

///|
/// A composition in progress: where it started, the text composed so far
/// (upstream's prevInput), and the mark over it.
priv struct Composing {
  start : @selection.Pos
  mut text : String
  mut mark : @model.TextMarker
}

///|
fn Editor::mark_composing(
  self : Editor,
  start : @selection.Pos,
) -> @model.TextMarker {
  let doc = self.doc()
  doc.mark_text(
    start,
    doc.get_cursor(which="to"),
    options=@model.MarkOptions::new(class_name="CodeMirror-composing"),
  )
}

///|
/// An input method started composing (upstream's compositionstart): the
/// composed text will replace the selection.
pub fn Editor::compose_start(self : Editor) -> Unit {
  match self.composing {
    Some(c) => c.mark.clear()
    None => ()
  }
  let start = self.doc().get_cursor(which="from")
  self.composing = Some({ start, text: "", mark: self.mark_composing(start), })
}

///|
/// The composed text is now `text` (upstream's poll while composing): what
/// differs from the text before replaces it, before the cursor. Starts a
/// composition if none is in progress.
pub fn Editor::compose_update(self : Editor, text : String) -> Unit {
  if self.is_read_only() {
    return
  }
  if self.composing is None {
    self.compose_start()
  }
  guard self.composing is Some(c) else { return }
  let prev = c.text
  let mut same = 0
  let n = prev.length().min(text.length())
  while same < n && prev.code_unit_at(same) == text.code_unit_at(same) {
    same += 1
  }
  if same < prev.length() || same < text.length() {
    self.apply_input(
      text.unsafe_view(start=same, end=text.length()).to_owned(),
      prev.length() - same,
      "*compose",
    )
  }
  c.text = text
  c.mark.clear()
  c.mark = self.mark_composing(c.start)
}

///|
/// The input method committed `text` (upstream's compositionend): it
/// replaces the composed text, and the composition ends.
pub fn Editor::compose_commit(self : Editor, text : String) -> Unit {
  self.compose_update(text)
  self.compose_end()
}

///|
/// The input method gave up: the composed text is removed, and the
/// composition ends.
pub fn Editor::compose_cancel(self : Editor) -> Unit {
  if self.composing is Some(_) {
    self.compose_update("")
  }
  self.compose_end()
}

///|
fn Editor::compose_end(self : Editor) -> Unit {
  match self.composing {
    Some(c) => c.mark.clear()
    None => ()
  }
  self.composing = None
}

///|
/// The composed text's range, while an input method composes.
pub fn Editor::composing_range(
  self : Editor,
) -> (@selection.Pos, @selection.Pos)? {
  match self.composing {
    Some(c) => c.mark.find()
    None => None
  }
}
