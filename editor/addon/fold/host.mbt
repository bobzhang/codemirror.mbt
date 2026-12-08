// The browser editor as a fold host, for the portable finders.

///|
/// The browser editor, as `@folding` reads it.
priv struct CoreFold {
  cm : Editor
}

///|
impl @folding.FoldHost for CoreFold with fn doc(self) {
  self.cm.get_doc()
}

///|
impl @folding.FoldHost for CoreFold with fn token_type_at(self, pos) {
  self.cm.get_token_type_at(pos)
}

///|
impl @folding.FoldHost for CoreFold with fn token_at(self, pos) {
  self.cm.get_token_at(pos)
}

///|
impl @folding.FoldHost for CoreFold with fn mode_at(self, pos) {
  self.cm.get_mode_at(pos)
}

///|
impl @folding.FoldHost for CoreFold with fn tab_size(self) {
  self.cm.options().tab_size
}

///|
impl @folding.FoldHost for CoreFold with fn is_fold(_, m) {
  is_fold_marker(m)
}

///|
/// A portable finder, as the browser editor's.
fn portable(f : @folding.RangeFinder) -> RangeFinder {
  (cm, pos) => f(({ cm, } : CoreFold), pos)
}
