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
//   `update_doc`, whatever hosts the document, including the checkpoints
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
  /// The mode and tab size the checkpoints were computed with.
  mut mode : @mode.Mode?
  mut tab_size : Int32
  /// Counts the edits, so that a replay during which the document changed
  /// (a tokenizer or callback editing it) publishes nothing.
  mut edits : Int32
  /// Whether `update_doc` is changing the lines: a query from one of its
  /// callbacks sees them half changed, and publishes nothing.
  mut updating : Bool
}

///|
fn ExactCache::new() -> ExactCache {
  { lines: 0, mode: None, tab_size: 0, edits: 0, updating: false, }
}

///|
/// Forget every checkpoint: they will be recomputed before they are
/// trusted.
fn ExactCache::empty(self : ExactCache) -> Unit {
  self.lines = 0
}

///|
/// An edit is about to change line `line` (or lines from it on): no
/// checkpoint at or past it stays valid, nor any below it that looked ahead
/// to it.
///
/// None of those can become valid again without being recomputed. A replay
/// carries the lookahead on (`tried_ahead` counts down line by line), so
/// every checkpoint between a line and the line it looked ahead to reads
/// that line too. A replay past the edit must therefore start from a
/// checkpoint below all of them, and rewrites them.
fn exact_changed(doc : Doc, line : Int32) -> Unit {
  let cache = doc.exact
  cache.edits += 1
  cache.lines = imax(0, imin(cache.lines, line - doc.first))
}

///|
/// `update_doc` brackets its changes with these.
fn exact_update_started(doc : Doc, line : Int32) -> Unit {
  exact_changed(doc, line)
  doc.exact.updating = true
}

///|
fn exact_update_finished(doc : Doc) -> Unit {
  doc.exact.updating = false
  doc.exact.edits += 1
}

///|
/// Whether the checkpoint after line `at` read only lines the cache still
/// trusts.
fn exact_valid(doc : Doc, at : Int32, checkpoint : ExactCheckpoint) -> Bool {
  at + checkpoint.ahead < doc.first + doc.exact.lines
}

///|
/// The mode state before line `n`, exactly as a replay from the first line
/// gives it.
///
/// For a mode with `independent_copies`, it replays from the nearest valid
/// exact checkpoint, saving one every fifth line and before `n`: the first
/// query replays from the first line, later ones from the nearest checkpoint
/// below the last edit that did not look ahead to it. For
/// other modes it replays from the first line every time. Long lines are
/// read in full, as `precise` reads them.
///
/// The checkpoints are keyed to the mode's identity and the tab size. A host
/// that changes what a mode does without a new `Mode` (registering an inner
/// mode, say) calls `reset_highlighting`, as the highlighter needs too.
pub fn exact_state_before(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
) -> &@mode.ModeState {
  let mode = doc.mode
  if !mode.has_state {
    return (mode.start_state)(0)
  }
  let n = imax(doc.first, imin(n, doc.first + doc.size()))
  let cache = doc.exact
  let caching = mode.independent_copies
  if !(cache.mode is Some(m) && physical_equal(m, mode)) ||
    cache.tab_size != cfg.tab_size {
    cache.mode = Some(mode)
    cache.tab_size = cfg.tab_size
    cache.empty()
  }
  // The nearest valid checkpoint: none lies at or past `first + lines`.
  let mut start = doc.first
  let mut from : ExactCheckpoint? = None
  let mut search = if caching { imin(n, doc.first + cache.lines) } else { 0 }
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
  let edits = cache.edits
  let saved : Array[(Line, ExactCheckpoint?)] = []
  doc.iter_range(start, n, line => {
    process_line(doc, cfg, line.text, context)
    let pos = context.line
    if caching {
      saved.push(
        (
          line,
          if pos == n - 1 || (pos - doc.first) % 5 == 0 {
            Some({ state: context.state.copy(), ahead: context.tried_ahead, })
          } else {
            None
          },
        ),
      )
    }
    context.next_line()
    false
  })
  // Publish only what was computed from one version of the document.
  if caching && !cache.updating && cache.edits == edits {
    for entry in saved {
      entry.0.exact_after = entry.1
    }
    // Every line from a valid start up to `n` was just replayed.
    cache.lines = imax(cache.lines, n - doc.first)
  }
  context.state
}
