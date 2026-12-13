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
/// Whether there is a fold at `pos`.
pub fn is_folded(host : &FoldHost, pos : Pos) -> Bool {
  host.doc().find_marks_at(pos).iter().any(m => host.is_fold(m))
}

///|
/// The range to fold at `pos`, as upstream's foldCode picks it: the range
/// `finder` finds there (spanning at least `min_fold_size` lines), unless
/// it is folded already.
///
/// Note: has the side effect of clearing (unfolding) any existing fold at
/// `range.from` whenever `force` is not `Fold`. Pass `force=Fold` for a
/// pure range query without unfolding. With `scan_up`, lines above are tried
/// in turn while nothing is found. Returns `None` when nothing is to be
/// folded (including when an existing fold was cleared).
pub fn find_fold(
  host : &FoldHost,
  pos : Pos,
  finder : RangeFinder,
  min_fold_size~ : Int32 = 0,
  scan_up~ : Bool = false,
  force~ : FoldForce = Toggle,
) -> FoldRange? {
  let doc = host.doc()
  let get_range = (pos : Pos, allow_folded : Bool) => {
    let range = match finder(host, pos) {
      Some(r) if r.to.line - r.from.line >= min_fold_size => r
      _ => return (None, false)
    }
    if force is Fold {
      return (Some(range), false)
    }
    let mut cleared = false
    for m in doc.find_marks_at(range.from) {
      if host.is_fold(m) {
        if !allow_folded {
          return (None, false)
        }
        cleared = true
        m.clear()
      }
    }
    (Some(range), cleared)
  }
  let mut pos = pos
  let mut found = get_range(pos, true)
  if scan_up {
    while found.0 is None && pos.line > doc.first_line() {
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
pub fn finder_named(name : String) -> RangeFinder? {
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
/// The finders for the mode at `pos`, as upstream's getHelpers(pos, "fold")
/// finds them: those its `fold` property names (one or a list), else its
/// helper type's or its name's; then the comment finder, for a mode with
/// block comments (upstream's global "comment" helper).
pub fn mode_finders(host : &FoldHost, pos : Pos) -> Array[RangeFinder] {
  let mode = host.mode_at(pos)
  let found = []
  let named : Array[String] = []
  let add = (name : String) => {
    match finder_named(name) {
      Some(f) => {
        found.push(f)
        named.push(name)
      }
      None => ()
    }
  }
  match mode.props.get("fold") {
    Some(String(name)) => add(name)
    Some(Array(names)) =>
      for n in names {
        if n is String(name) {
          add(name)
        }
      }
    _ =>
      match mode.helper_type {
        Some(t) if finder_named(t) is Some(_) => add(t)
        _ => add(mode.name)
      }
  }
  // (Once: upstream adds a global helper only when not found already.)
  if mode.block_comment_start is Some(s) &&
    s != "" &&
    mode.block_comment_end is Some(e) &&
    e != "" &&
    !named.contains("comment") {
    found.push(comment_finder)
  }
  found
}

///|
/// The default finder: the finders of the mode at the position, in turn
/// (upstream's "auto").
pub fn auto_finder(host : &FoldHost, start : Pos) -> FoldRange? {
  for f in mode_finders(host, start) {
    match f(host, start) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  None
}
