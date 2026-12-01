///|
/// What a document needs from the editor that displays it: running work
/// inside an editor operation, that operation's bookkeeping, and the editor's
/// own copies of document events. Document-side code reaches the editor only
/// through this trait (see `Doc::host`), so the document model can later move
/// out of `core` with the editor implementing the trait.
priv trait DocHost {
  /// Whether an editor operation is in progress.
  fn in_operation(Self) -> Bool
  /// Run `f` inside a new editor operation.
  fn run_in_operation(Self, () -> Unit) -> Unit
  /// The id of the operation in progress.
  fn operation_id(Self) -> Int32?
  /// Whether input handling has asked to ignore edits.
  fn suppress_edits(Self) -> Bool
  /// Whether the editor has a handler for the event.
  fn has_handler(Self, String) -> Bool
  /// Signal `beforeChange` on the editor.
  fn signal_before_change(Self, BeforeChange) -> Unit
  /// Signal `beforeSelectionChange` on the editor.
  fn signal_before_selection_change(Self, BeforeSelectionChange) -> Unit
  /// A `beforeChange` handler canceled the change: resync the input.
  fn change_canceled(Self) -> Unit
  /// The document's selection changed: update the input and the selection
  /// display, and signal `cursorActivity`.
  fn selection_changed(Self) -> Unit
  /// A marker gained its first line during the operation, so it may have
  /// become visible.
  fn marker_maybe_unhidden(Self, TextMarker) -> Unit
  /// A marker lost its last line during the operation, so it may have become
  /// hidden.
  fn marker_maybe_hidden(Self, TextMarker) -> Unit
}

///|
impl DocHost for Editor with fn in_operation(self) {
  self.cur_op is Some(_)
}

///|
impl DocHost for Editor with fn run_in_operation(self, f) {
  run_in_op(self, f)
}

///|
impl DocHost for Editor with fn operation_id(self) {
  self.cur_op.map(op => op.id)
}

///|
impl DocHost for Editor with fn suppress_edits(self) {
  self.state.suppress_edits
}

///|
impl DocHost for Editor with fn has_handler(self, ty) {
  self.emitter.has_handler(ty)
}

///|
impl DocHost for Editor with fn signal_before_change(self, obj) {
  self.emitter.signal("beforeChange", [Ed(self), BeforeChangeArg(obj)])
}

///|
impl DocHost for Editor with fn signal_before_selection_change(self, obj) {
  self.emitter.signal("beforeSelectionChange", [Ed(self), BeforeSel(obj)])
}

///|
impl DocHost for Editor with fn change_canceled(self) {
  self.cur_op.unwrap().update_input = 2
}

///|
impl DocHost for Editor with fn selection_changed(self) {
  let op = self.cur_op.unwrap()
  op.update_input = 1
  op.selection_changed = true
  signal_cursor_activity(self)
}

///|
impl DocHost for Editor with fn marker_maybe_unhidden(self, marker) {
  match self.cur_op {
    Some(op) => {
      let hidden = op.maybe_hidden_markers
      if hidden is None || index_of_phys(hidden.unwrap(), marker) == -1 {
        match op.maybe_unhidden_markers {
          Some(arr) => arr.push(marker)
          None => op.maybe_unhidden_markers = Some([marker])
        }
      }
    }
    None => ()
  }
}

///|
impl DocHost for Editor with fn marker_maybe_hidden(self, marker) {
  match self.cur_op {
    Some(op) =>
      match op.maybe_hidden_markers {
        Some(arr) => arr.push(marker)
        None => op.maybe_hidden_markers = Some([marker])
      }
    None => ()
  }
}

///|
/// The editor displaying this document, as seen by document-side code.
fn Doc::host(self : Doc) -> &DocHost? {
  self.cm.map(cm => cm as &DocHost)
}

///|
/// Run `f` inside an editor operation if the document is displayed and no
/// operation is in progress; otherwise run it directly.
fn Doc::ensure_operation(self : Doc, f : () -> Unit) -> Unit {
  match self.host() {
    Some(host) =>
      if host.in_operation() {
        f()
      } else {
        host.run_in_operation(f)
      }
    None => f()
  }
}

///|
/// `ensure_operation` for work that returns a value.
fn[T] Doc::ensure_operation_val(self : Doc, f : () -> T) -> T {
  match self.host() {
    Some(host) =>
      if host.in_operation() {
        f()
      } else {
        let result : Ref[T?] = { val: None, }
        host.run_in_operation(() => result.val = Some(f()))
        result.val.unwrap()
      }
    None => f()
  }
}
