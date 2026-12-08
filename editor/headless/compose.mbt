// Input-method composition, as upstream's TextareaInput: the text being
// composed is document text, inserted as it changes (origin "*compose", so
// one undo removes a whole composition) and marked "CodeMirror-composing"
// for display, until the input method commits or cancels it.

///|
/// A composition in progress: the composed text that is in the document,
/// before the cursors (upstream's prevInput; empty after another operation
/// moved on), and the mark over it at the primary cursor.
priv struct Composing {
  mut text : String
  mut mark : @model.TextMarker?
}

///|
/// Mark `from` to `to` as composed text (nothing when they are equal).
fn Editor::mark_composing(
  self : Editor,
  from : @selection.Pos,
  to : @selection.Pos,
) -> @model.TextMarker? {
  if @selection.cmp(from, to) >= 0 {
    return None
  }
  Some(
    self
    .doc()
    .mark_text(
      from,
      to,
      options=@model.MarkOptions::new(class_name="CodeMirror-composing"),
    ),
  )
}

///|
fn Composing::unmark(self : Composing) -> Unit {
  match self.mark {
    Some(m) => m.clear()
    None => ()
  }
  self.mark = None
}

///|
/// Whether an input method is composing.
pub fn Editor::is_composing(self : Editor) -> Bool {
  self.composing is Some(_)
}

///|
/// An input method started composing (upstream's compositionstart): the
/// composed text will replace the selection, which is marked meanwhile.
/// Nothing happens in a read-only editor.
pub fn Editor::compose_start(self : Editor) -> Unit {
  if self.is_read_only() {
    return
  }
  self.compose_end()
  let doc = self.doc()
  let mark = self.mark_composing(
    doc.get_cursor(which="from"),
    doc.get_cursor(which="to"),
  )
  self.composing = Some({ text: "", mark, })
}

///|
/// The composed text is now `text` (upstream's poll while composing): what
/// differs from the text before replaces it, before the cursors, in one
/// operation. Starts a composition if none is in progress.
pub fn Editor::compose_update(self : Editor, text : String) -> Unit {
  self.compose_to(text, mark=true)
}

///|
fn Editor::compose_to(self : Editor, text : String, mark~ : Bool) -> Unit {
  if self.is_read_only() {
    return
  }
  if self.composing is None {
    self.compose_start()
  }
  self.in_compose = true
  self.ops.run(() => {
    guard self.composing is Some(c) else { return }
    c.unmark()
    // Upstream starts over after a newline: what is before it stays.
    let prev = if c.text.contains("\n") { "" } else { c.text }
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
    // A listener may have ended the composition meanwhile.
    guard self.composing is Some(c) else { return }
    c.text = text
    if mark {
      // The composed text ends at the primary cursor (whatever the input
      // re-indented before it).
      let doc = self.doc()
      let head = doc.get_cursor()
      let start = doc.pos_from_index(doc.index_from_pos(head) - text.length())
      c.mark = self.mark_composing(start, head)
    }
  })
  self.in_compose = false
}

///|
/// The input method committed `text` (upstream's compositionend): it
/// replaces the composed text, and the composition ends.
pub fn Editor::compose_commit(self : Editor, text : String) -> Unit {
  self.compose_to(text, mark=false)
  self.compose_end()
}

///|
/// The input method gave up: the composed text is removed, and the
/// composition ends.
pub fn Editor::compose_cancel(self : Editor) -> Unit {
  if self.composing is Some(_) {
    self.compose_to("", mark=false)
  }
  self.compose_end()
}

///|
fn Editor::compose_end(self : Editor) -> Unit {
  match self.composing {
    Some(c) => c.unmark()
    None => ()
  }
  self.composing = None
}

///|
/// Another operation changed the document or the selection while an input
/// method composes (upstream's input.reset): the composed text stays as it
/// is, and what the input method composes next is inserted at the cursor.
fn Editor::compose_reset(self : Editor) -> Unit {
  match self.composing {
    Some(c) if !self.in_compose => {
      c.unmark()
      c.text = ""
    }
    _ => ()
  }
}

///|
/// The composed text's range at the primary cursor, while an input method
/// composes.
pub fn Editor::composing_range(
  self : Editor,
) -> (@selection.Pos, @selection.Pos)? {
  match self.composing {
    Some({ mark: Some(m), .. }) => m.find()
    _ => None
  }
}
