// Input-method composition, as upstream's TextareaInput: the text being
// composed is document text, inserted as it changes (origin "*compose", so
// one undo removes a whole composition) and marked "CodeMirror-composing"
// for display, until the input method commits or cancels it.

///|
/// A composition in progress: the composed text that is in the document,
/// before the cursors (upstream's prevInput; empty after another operation
/// moved on), and the mark over it at the primary cursor.
priv struct Composing {
  /// The composed text (lines joined with "\n").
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
  // Starting is not another operation's edit.
  if self.ops.active() {
    self.ops.touched = false
  }
}

///|
/// The composed text is now `text` (upstream's poll while composing): what
/// differs from the text before replaces it, before the cursors, in one
/// operation. Starts a composition if none is in progress.
pub fn Editor::compose_update(self : Editor, text : String) -> Unit {
  self.compose_to(text, mark=true)
}

///|
/// The length `text` (lines joined with "\n") takes in the document.
fn Editor::doc_length(self : Editor, text : String, lines : Int32) -> Int32 {
  text.length() + (lines - 1) * (self.doc().line_separator().length() - 1)
}

///|
fn Editor::compose_to(self : Editor, text : String, mark~ : Bool) -> Unit {
  if self.is_read_only() {
    return
  }
  if self.composing is None {
    self.compose_start()
  }
  self.ops.run(() => {
    // Another operation's edits earlier in this one: start afresh.
    if self.ops.touched {
      self.compose_reset()
      self.ops.touched = false
    }
    guard self.composing is Some(c) else { return }
    let doc = self.doc()
    // Split as the input is (any line break).
    let split = @model.split_lines_auto(text)
    let text = split.join("\n")
    let lines = split.length()
    let prev = c.text
    // Nothing new: the composition stays as it is (marked as it was).
    if text == prev {
      return
    }
    let changes = self.ops.changes
    let canceled = self.ops.canceled
    // Only what differs from the text before is replaced: after the common
    // start (not within a surrogate pair), the rest of it before each
    // cursor.
    let mut same = 0
    let n = prev.length().min(text.length())
    while same < n && prev.code_unit_at(same) == text.code_unit_at(same) {
      same += 1
    }
    if same > 0 && prev.code_unit_at(same - 1).is_leading_surrogate() {
      same -= 1
    }
    let del = prev.unsafe_view(start=same, end=prev.length()).to_owned()
    let ins = text.unsafe_view(start=same, end=text.length()).to_owned()
    let del_lines = @model.split_lines_auto(del).length()
    if del_lines > 1 {
      // Over several lines: replaced as ranges (a count of units deleted
      // stays on one line), at every cursor.
      let back = self.doc_length(del, del_lines)
      let ranges = doc.sel
        .ranges()
        .map(r => {
          let start = doc.pos_from_index(doc.index_from_pos(r.head) - back)
          @selection.Range::new(start, r.head)
        })
      let sel = @model.Selection::new(ranges, doc.sel.prim_index())
      self.apply_input(ins, 0, "*compose", sel~)
    } else {
      self.apply_input(ins, del.length(), "*compose")
    }
    // A listener may have ended or replaced the composition meanwhile:
    // this update is then over.
    guard self.composing is Some(now) && physical_equal(now, c) else { return }
    let applied = self.ops.changes != changes && self.ops.canceled == canceled
    if !applied {
      // Canceled or blocked. A listener that moved on: start afresh.
      // Otherwise the composition stays as it was, marked as it was (as
      // upstream marks from its start to the cursor again).
      if self.ops.touched {
        c.unmark()
        c.text = ""
        self.ops.touched = false
      }
      return
    }
    // The composition's own edits are not another operation's.
    self.ops.touched = false
    c.unmark()
    // The composed text ends at the primary cursor (whatever the input
    // re-indented before it); if it is not there, what comes next is
    // inserted afresh.
    let head = doc.get_cursor()
    let start = doc.pos_from_index(
      doc.index_from_pos(head) - self.doc_length(text, lines),
    )
    if doc.get_range(start, head, line_sep="\n") == text {
      c.text = text
      if mark {
        c.mark = self.mark_composing(start, head)
      }
    } else {
      c.text = ""
    }
  })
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
    Some(c) => {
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
