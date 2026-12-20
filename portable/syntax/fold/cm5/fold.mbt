// Which range to fold (upstream foldCode's choice of range), and the
// finders a mode names.

///|
/// How a fold treats an existing fold.
pub(all) enum FoldForce {
  /// Fold if unfolded, unfold if folded.
  Toggle
  /// Only fold.
  Fold
  /// Only unfold.
  Unfold
}

///|
/// The range to fold at `pos`, as upstream's foldCode picks it: the range
/// `finder` finds there (spanning at least `min_fold_size` lines), unless
/// it is folded already.
///
/// Unless `force` is `Fold`, a fold at the range's start is cleared
/// (unfolded) through `folds`: pass `force=Fold` for a query that unfolds
/// nothing. With `scan_up`, lines above are tried in turn, from their
/// start, while nothing is found; a range folded already is passed over
/// there. Returns `None` when nothing is to be folded (including when an
/// existing fold was cleared).
pub fn find_fold(
  source : &Source,
  folds : &Folds,
  pos : Pos,
  finder : Finder,
  min_fold_size~ : Int32 = 0,
  scan_up~ : Bool = false,
  force~ : FoldForce = Toggle,
) -> Range? {
  let get_range = (pos : Pos, allow_folded : Bool) => {
    let range = match finder(source, pos) {
      Some(r) if r.to.line - r.from.line >= min_fold_size => r
      _ => return (None, false)
    }
    if force is Fold || !folds.folded(range.from) {
      return (Some(range), false)
    }
    if !allow_folded {
      return (None, false)
    }
    folds.unfold(range.from)
    (Some(range), true)
  }
  let mut pos = pos
  let mut found = get_range(pos, true)
  if scan_up {
    while found.0 is None && pos.line > source.first_line() {
      pos = Pos::new(pos.line - 1, 0)
      found = get_range(pos, false)
    }
  }
  guard found is (Some(range), false) else { return None }
  if force is Unfold {
    return None
  }
  Some(range)
}

///|
/// The finder upstream registers under a fold helper's name.
pub fn finder_named(name : String) -> Finder? {
  match name {
    "brace" => Some(brace_finder)
    "brace-paren" => Some(brace_paren_finder)
    "import" => Some(import_finder)
    "include" => Some(include_finder)
    "indent" => Some(indent_finder)
    "markdown" => Some(markdown_finder)
    "comment" => Some(comment_finder)
    _ => None
  }
}

///|
/// The fold helpers for the mode at `pos`, by name, as upstream's
/// getHelpers(pos, "fold") finds them: those its `fold` property names
/// (one or a list), else its helper type's or its name's; then "comment",
/// for a mode with block comments (upstream's global helper). Only names
/// `finder_named` knows are kept, as upstream keeps registered ones.
pub fn mode_helpers(source : &Source, pos : Pos) -> Array[String] {
  let mode = source.mode(pos)
  let named : Array[String] = []
  let add = (name : String) => {
    if finder_named(name) is Some(_) {
      named.push(name)
    }
  }
  match mode.fold {
    Some(names) => names.each(add)
    None =>
      match mode.helper_type {
        Some(t) if finder_named(t) is Some(_) => add(t)
        _ => add(mode.name)
      }
  }
  // (Once: upstream adds a global helper only when not found already.)
  if mode.block_comment is Some((s, e)) &&
    s != "" &&
    e != "" &&
    !named.contains("comment") {
    named.push("comment")
  }
  named
}

///|
/// The default finder: the fold helpers of the mode at the position, in
/// turn (upstream's "auto").
pub fn auto_finder(source : &Source, start : Pos) -> Range? {
  for name in mode_helpers(source, start) {
    match finder_named(name) {
      Some(f) =>
        match f(source, start) {
          Some(r) => return Some(r)
          None => ()
        }
      None => ()
    }
  }
  None
}
