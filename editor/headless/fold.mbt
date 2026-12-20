// Code folding in a headless editor (upstream's fold addon, with
// @cm5's finders): a fold is a collapsed mark shown as its replacement
// text.

///|
fn sel_pos(pos : @fold.Pos) -> @selection.Pos {
  @selection.Pos::new(pos.line, pos.ch)
}

///|
fn fold_pos(pos : @selection.Pos) -> @fold.Pos {
  @fold.Pos::new(pos.line, pos.ch)
}

///|
pub impl @cm5.Source for Editor with fn first_line(self) {
  self.session.doc.first_line()
}

///|
pub impl @cm5.Source for Editor with fn last_line(self) {
  self.session.doc.last_line()
}

///|
pub impl @cm5.Source for Editor with fn line(self, n) {
  self.session.doc.get_line(n)
}

///|
pub impl @cm5.Source for Editor with fn tab_size(self) {
  self.tab_width()
}

///|
pub impl @cm5.Source for Editor with fn token_style(self, pos) {
  @model.token_type_at(self.session.doc, self.highlight_config(), sel_pos(pos))
}

///|
pub impl @cm5.Source for Editor with fn token(self, pos) {
  let t = @model.take_token(
    self.session.doc,
    self.highlight_config(),
    sel_pos(pos),
    false,
  )
  { start: t.start, end: t.end, string: t.string, style: t.type_, }
}

///|
pub impl @cm5.Source for Editor with fn mode(self, pos) {
  @model.mode_at(self.session.doc, self.highlight_config(), sel_pos(pos)).fold_info()
}

///|
pub impl @cm5.Folds for Editor with fn folded(self, pos) {
  self.is_folded(sel_pos(pos))
}

///|
pub impl @cm5.Folds for Editor with fn unfold(self, pos) {
  for m in self.session.doc.find_marks_at(sel_pos(pos)) {
    if m.opts.is_fold {
      m.clear()
    }
  }
}

///|
/// Fold (or unfold) the code at `pos`, as upstream's foldCode: the range
/// `finder` finds there (by default the finders the mode names), shown as
/// `widget` text, and unfolded when the cursor enters it (unless
/// `clear_on_enter` is false).
pub fn Editor::fold_code(
  self : Editor,
  pos : @selection.Pos,
  finder? : @cm5.Finder,
  widget~ : String = "\u{2194}",
  min_fold_size~ : Int32 = 0,
  scan_up~ : Bool = false,
  clear_on_enter~ : Bool = true,
  force~ : @cm5.FoldForce = Toggle,
) -> Unit {
  let finder = finder.unwrap_or(@cm5.auto_finder)
  guard @cm5.find_fold(
      self,
      self,
      fold_pos(pos),
      finder,
      min_fold_size~,
      scan_up~,
      force~,
    )
    is Some(range) else {
    return
  }
  ignore(
    self
    .doc()
    .mark_text(
      sel_pos(range.from),
      sel_pos(range.to),
      options=@model.MarkOptions::new(
        replaced_text=widget,
        clear_on_enter~,
        is_fold=true,
      ),
    ),
  )
}

///|
/// Whether there is a fold at `pos`.
pub fn Editor::is_folded(self : Editor, pos : @selection.Pos) -> Bool {
  self.session.doc.find_marks_at(pos).iter().any(m => m.opts.is_fold)
}

///|
/// Fold or unfold every line, as upstream's foldAll and unfoldAll.
fn Editor::each_line_fold(self : Editor, force : @cm5.FoldForce) -> Unit {
  self.operation(() => {
    let doc = self.doc()
    for i = doc.first_line(); i <= doc.last_line(); i = i + 1 {
      self.fold_code(@selection.Pos::new(i, 0), force~)
    }
  })
}

///|
/// Upstream's fold commands: toggleFold, fold, unfold, foldAll, unfoldAll.
fn install_fold_commands() -> Unit {
  define_command("toggleFold", ed => ed.fold_code(ed.doc().get_cursor()))
  define_command("fold", ed => ed.fold_code(ed.doc().get_cursor(), force=Fold))
  define_command("unfold", ed => {
    ed.fold_code(ed.doc().get_cursor(), force=Unfold)
  })
  define_command("foldAll", ed => ed.each_line_fold(Fold))
  define_command("unfoldAll", ed => ed.each_line_fold(Unfold))
}

///|
/// What a fold gutter shows for a line (upstream's foldgutter markers).
pub(all) enum FoldMark {
  /// Nothing to fold here.
  NoFold
  /// A range can be folded from this line (upstream's indicatorOpen).
  CanFold
  /// A fold starts on this line (upstream's indicatorFolded).
  Folded
}

///|
/// The fold that starts on line `line`, if any (upstream's isFolded in
/// foldgutter).
fn Editor::fold_starting(self : Editor, line : Int32) -> @model.TextMarker? {
  let doc = self.doc()
  for
    m in doc.find_marks(
      @selection.Pos::new(line, 0),
      @selection.Pos::new(line + 1, 0),
    ) {
    if m.opts.is_fold && m.find_side(-1) is Some(from) && from.line == line {
      return Some(m)
    }
  }
  None
}

///|
/// The fold gutter's marker for line `line`: folded where a fold starts,
/// else foldable where the mode's finders find a range from the line's
/// start (as upstream's updateFoldInfo). Whether a line is foldable is
/// kept until the document changes.
pub fn Editor::fold_mark(self : Editor, line : Int32) -> FoldMark {
  if self.fold_starting(line) is Some(_) {
    return Folded
  }
  let at = (self.ops.changes, self.session.mode_gen)
  if self.foldable_at != at {
    self.foldable.clear()
    self.foldable_at = at
  }
  let can = match self.foldable.get(line) {
    Some(b) => b
    None => {
      let b = @cm5.auto_finder(self, @fold.Pos::new(line, 0)) is Some(_)
      self.foldable[line] = b
      b
    }
  }
  if can {
    CanFold
  } else {
    NoFold
  }
}

///|
/// A click on line `line`'s fold marker (upstream's onGutterClick): unfold
/// the fold starting there, or fold from the line's start.
pub fn Editor::toggle_fold_line(self : Editor, line : Int32) -> Unit {
  match self.fold_starting(line) {
    Some(m) => m.clear()
    None => self.fold_code(@selection.Pos::new(line, 0))
  }
}
