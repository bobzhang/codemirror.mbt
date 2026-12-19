// The exact query: the mode state before a line exactly as a replay from the
// first line gives it, for smart indentation. It keeps its own checkpoints
// and its own record of what they can be trusted for, apart from the
// highlighter's, so the approximate and precise paths behave as in
// CodeMirror and nothing they do can make an exact answer stale:
//
// - The highlighter's states can come from a guessed restart, skip a long
//   line, or rest on a mode frontier that moves over lines it did not
//   recompute. The exact query reads none of them.
// - Edits invalidate exact checkpoints where the text changes, in
//   `update_doc`, whatever hosts the document, and also the checkpoints
//   below an edit whose lookahead reached it, found or not (past the end).
// - Positions are relative to the document's first line, so a linked
//   document renumbered by an edit above it keeps its checkpoints.

///|
/// A mode state saved by the exact query, and how many lines past its own
/// line the mode asked to look at while computing it.
struct ExactCheckpoint {
  state : &@mode.ModeState
  ahead : Int32
}

///|
/// What the exact query may trust: a checkpoint after line `first + k` is
/// valid when every line it read, `k + ahead` included, is below
/// `first + lines`.
struct ExactCache {
  /// How many lines from the first have not changed since the exact
  /// checkpoints among them were computed.
  mut lines : Int32
  /// The mode the checkpoints were computed with.
  mut mode : @mode.Mode?
  /// The most any checkpoint looked ahead, bounding how far below an edit a
  /// checkpoint can depend on it.
  mut ahead : Int32
}

///|
fn ExactCache::new() -> ExactCache {
  { lines: 0, mode: None, ahead: 0, }
}

///|
/// An edit is about to change line `line` (or lines from it on): no
/// checkpoint at or past it stays valid, and those below it that looked
/// ahead to it are dropped, so that a later replay that moves `lines` past
/// the edit cannot make them valid again.
fn exact_changed(doc : Doc, line : Int32) -> Unit {
  let cache = doc.exact
  cache.lines = imin(cache.lines, line - doc.first)
  for at = imax(doc.first, line - cache.ahead); at < line; at = at + 1 {
    let handle = get_line(doc, at)
    if handle.exact_after is Some(checkpoint) && at + checkpoint.ahead >= line {
      handle.exact_after = None
    }
  }
}

///|
/// Whether the checkpoint after line `at` read only lines the cache still
/// trusts.
fn exact_valid(doc : Doc, at : Int32, checkpoint : ExactCheckpoint) -> Bool {
  at + checkpoint.ahead < doc.first + doc.exact.lines
}

///|
/// The mode state before line `n`, exactly as a replay from the first line
/// gives it. It replays from the nearest valid exact checkpoint, saving one
/// every fifth line and before `n`. The first query replays from the first
/// line; later ones replay from the last change or the last checkpoint.
/// Long lines are read in full, as `precise` reads them.
pub fn exact_state_before(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
) -> &@mode.ModeState {
  let mode = doc.mode
  if !mode.has_state {
    return (mode.start_state)(0)
  }
  let cache = doc.exact
  if !(cache.mode is Some(m) && physical_equal(m, mode)) {
    cache.mode = Some(mode)
    cache.lines = 0
  }
  let n = imax(doc.first, imin(n, doc.first + doc.size()))
  // The nearest valid checkpoint: none lies at or past `first + lines`.
  let mut start = doc.first
  let mut from : ExactCheckpoint? = None
  let mut search = imin(n, doc.first + cache.lines)
  while search > doc.first {
    if get_line(doc, search - 1).exact_after is Some(checkpoint) &&
      exact_valid(doc, search - 1, checkpoint) {
      start = search
      from = Some(checkpoint)
      break
    }
    search -= 1
  }
  let context = match from {
    Some(checkpoint) =>
      Context::new(
        doc,
        checkpoint.state.copy(),
        start,
        tried_ahead=imax(0, checkpoint.ahead - 1),
      )
    None => Context::new(doc, @mode.start_state(mode), start)
  }
  doc.iter_range(start, n, line => {
    process_line(doc, cfg, line.text, context)
    let pos = context.line
    line.exact_after = if pos == n - 1 || (pos - doc.first) % 5 == 0 {
      let ahead = context.tried_ahead
      cache.ahead = imax(cache.ahead, ahead)
      Some({ state: context.state.copy(), ahead, })
    } else {
      None
    }
    context.next_line()
    false
  })
  // Every line from a valid start up to `n` was just replayed.
  cache.lines = imax(cache.lines, n - doc.first)
  context.state
}
