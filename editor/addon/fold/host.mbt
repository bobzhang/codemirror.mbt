// The browser editor as a fold source, for @cm5's finders.

///|
/// The browser editor, as `@cm5` reads it.
priv struct CoreFold {
  cm : Editor
}

///|
fn sel_pos(pos : @syntax_fold.Pos) -> Pos {
  Pos::new(pos.line, pos.ch)
}

///|
fn fold_pos(pos : Pos) -> @syntax_fold.Pos {
  @syntax_fold.Pos::new(pos.line, pos.ch)
}

///|
impl @cm5.Source for CoreFold with fn first_line(self) {
  self.cm.first_line()
}

///|
impl @cm5.Source for CoreFold with fn last_line(self) {
  self.cm.last_line()
}

///|
impl @cm5.Source for CoreFold with fn line(self, n) {
  self.cm.get_line(n)
}

///|
impl @cm5.Source for CoreFold with fn tab_size(self) {
  self.cm.options().tab_size
}

///|
impl @cm5.Source for CoreFold with fn token_style(self, pos) {
  self.cm.get_token_type_at(sel_pos(pos))
}

///|
impl @cm5.Source for CoreFold with fn token(self, pos) {
  let t = self.cm.get_token_at(sel_pos(pos))
  { start: t.start, end: t.end, string: t.string, style: t.type_, }
}

///|
impl @cm5.Source for CoreFold with fn mode(self, pos) {
  self.cm.get_mode_at(sel_pos(pos)).fold_info()
}

///|
impl @cm5.Folds for CoreFold with fn folded(self, pos) {
  is_folded(self.cm, sel_pos(pos))
}

///|
impl @cm5.Folds for CoreFold with fn unfold(self, pos) {
  for m in self.cm.get_doc().find_marks_at(sel_pos(pos)) {
    if is_fold_marker(m) {
      m.clear()
    }
  }
}

///|
/// A portable finder, as the browser editor's.
fn portable(f : @cm5.Finder) -> RangeFinder {
  (cm, pos) => {
    f(({ cm, } : CoreFold), fold_pos(pos)).map(r => {
      from: sel_pos(r.from),
      to: sel_pos(r.to),
    })
  }
}
