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
  /// Moves on with every edit, renumbering, emptying and change of key, so
  /// that a replay during which any of these happened (a tokenizer or
  /// callback doing it) publishes nothing.
  mut generation : Int32
  /// How many `update_doc` calls are changing the lines, nested ones
  /// included: a query from one of their callbacks sees them half changed,
  /// and publishes nothing.
  mut updating : Int32
}

///|
fn ExactCache::new() -> ExactCache {
  { lines: 0, mode: None, tab_size: 0, generation: 0, updating: 0, }
}

///|
/// Forget every checkpoint: they will be recomputed before they are
/// trusted.
fn ExactCache::empty(self : ExactCache) -> Unit {
  self.lines = 0
  self.generation += 1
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
  cache.generation += 1
  cache.lines = imax(0, imin(cache.lines, line - doc.first))
}

///|
/// `update_doc` brackets its changes with these.
fn exact_update_started(doc : Doc, line : Int32) -> Unit {
  exact_changed(doc, line)
  doc.exact.updating += 1
}

///|
fn exact_update_finished(doc : Doc) -> Unit {
  doc.exact.updating -= 1
  doc.exact.generation += 1
}

///|
/// Whether the checkpoint after line `at` read only lines the cache still
/// trusts.
fn exact_valid(doc : Doc, at : Int32, checkpoint : ExactCheckpoint) -> Bool {
  // Relative to the first line, and by subtraction: `ahead` can reach past
  // the last line, where absolute line numbers would overflow.
  checkpoint.ahead < doc.exact.lines - (at - doc.first)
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
  exact_state_stamped(doc, cfg, n).0
}

///|
/// When an exact answer was computed: it still describes the document
/// while `ExactStamp::current` says so.
struct ExactStamp {
  generation : Int32
}

///|
/// Whether nothing has changed the document, its numbering, its mode or
/// the exact cache's key since the stamp was taken, and no change is under
/// way: an answer computed then still applies. During `update_doc` (from
/// one of its callbacks) lines may be half moved, so nothing is current.
pub fn ExactStamp::current(self : ExactStamp, doc : Doc) -> Bool {
  doc.exact.generation == self.generation && doc.exact.updating == 0
}

///|
/// `exact_state_before`, with a stamp taken before any mode callback ran.
/// A callback (tokenizing, copying, looking ahead) can change the document
/// during the replay; the state then reflects the text as it was read, and
/// the stamp is no longer current. So is it after any later change.
pub fn exact_state_stamped(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
) -> (&@mode.ModeState, ExactStamp) {
  let mode = doc.mode
  if !mode.has_state {
    let stamp = { generation: doc.exact.generation, }
    return ((mode.start_state)(0), stamp)
  }
  // Counted from the first line: the line after the last one can lie past
  // the largest `Int32`.
  let count = (n.to_int64() - doc.first.to_int64())
    .clamp(min=0L, max=doc.size().to_int64())
    .to_int()
  let cache = doc.exact
  let caching = mode.independent_copies
  if !(cache.mode is Some(m) && physical_equal(m, mode)) ||
    cache.tab_size != cfg.tab_size {
    cache.mode = Some(mode)
    cache.tab_size = cfg.tab_size
    cache.empty()
  }
  // Before any mode callback (`copy`, the start state, tokenizing) can
  // edit, renumber or re-key.
  let generation = cache.generation
  let stamp = { generation, }
  // The nearest valid checkpoint: none lies at or past `lines`.
  let mut start = 0
  let mut from : ExactCheckpoint? = None
  let mut search = if caching { imin(count, cache.lines) } else { 0 }
  while search > 0 {
    let at = doc.first + search - 1
    if get_line(doc, at).exact_after is Some(checkpoint) &&
      exact_valid(doc, at, checkpoint) {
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
        doc.first + start,
        tried_ahead=imax(0, checkpoint.ahead - 1),
      )
    None => Context::new(doc, @mode.start_state(mode), doc.first + start)
  }
  let saved : Array[(Line, ExactCheckpoint?)] = []
  // A callback can edit, renumber or delete the lines being read: read on
  // while they exist. The answer then reflects the text as it was read, and
  // nothing is published.
  let mut i = start
  while i < count && i < doc.size() {
    let line = get_line(doc, doc.first + i)
    // A callback may renumber the lines, even mid-line: look ahead from
    // this line wherever it is then.
    context.line = doc.first + i
    context.relative = Some(i)
    process_line(doc, cfg, line.text, context)
    if caching {
      saved.push(
        (
          line,
          if i == count - 1 || i % 5 == 0 {
            Some({ state: context.state.copy(), ahead: context.tried_ahead, })
          } else {
            None
          },
        ),
      )
    }
    context.next_line()
    i += 1
  }
  // Publish only what was computed from one version of the document, under
  // one key.
  if caching && cache.updating == 0 && cache.generation == generation {
    for entry in saved {
      entry.0.exact_after = entry.1
    }
    // Every line from a valid start up to `n` was just replayed.
    cache.lines = imax(cache.lines, count)
  }
  (context.state, stamp)
}
