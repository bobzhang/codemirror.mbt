///|
/// A typed token over half-open UTF-16 offsets of one line. Text between
/// tokens is a gap: it carries no tag and renders as plain text.
#derive(Eq, Debug)
pub(all) struct Token {
  start : Int32
  end : Int32
  tag : Tag
}

///|
/// Where a mode writes its tokens, and how it reads ahead.
///
/// `push` drops empty tokens and merges a token into the previous one when
/// both carry the same tag and touch. Modes write only styled text: every
/// offset not covered by a token is a gap.
///
/// `next_line(n)` returns the `n`th line after the current one. A mode may
/// read only as far as its declared `lookahead`, and an embedded mode no
/// further than the mode that embeds it. `lookahead()` says how far that is.
///
/// What the sink does with a mode's mistakes (a token out of order,
/// overlapping the one before or outside the line, or a read past the
/// mode's own declared lookahead) is chosen when it is made: see
/// `OnMistake`.
struct TokenSink {
  mut tokens : Array[Token]
  mut base : Int32
  /// How far the mode being run may read: its own lookahead, capped by
  /// every mode embedding it.
  mut limit : Int32
  /// The lookahead the mode being run declared itself.
  mut own : Int32
  /// One past the last offset the mode being run may push, in line offsets.
  mut line_end : Int32
  mut next_line : (Int32) -> StringView?
  on_mistake : OnMistake
  mut mistakes : Int32
  /// The ranges `embed` filled, outermost only, in line offsets; allocated
  /// on the first embed.
  mut embedded : Array[(Int32, Int32)]?
  /// Every `embed` call, in call order; allocated on the first.
  mut embeddings : Array[Embedding]?
  /// Whether to record `embeddings`.
  record : Bool
  /// How many `embed` calls are running.
  mut embedding : Int32
}

///|
/// What a `TokenSink` does when a mode makes a mistake.
#derive(Eq, Debug)
pub(all) enum OnMistake {
  /// Abort, so that a test fails on the mode's bug.
  Abort
  /// Trim or drop the bad token, answer the bad read with `None`, and count
  /// the mistake in `TokenSink::mistakes()`: an editor uses this, so that a
  /// bug in one mode cannot take it down.
  Repair
}

///|
/// An empty sink that handles a mode's mistakes as `on_mistake` says.
/// `next_line(n)` answers lookahead requests; without it the current line
/// is treated as the last one. With `embeddings`, it records every `embed`
/// call (`TokenSink::embeddings`), as the fold pass needs.
#alias(new, pending_deprecated="Use `TokenSink(...)` instead")
pub fn TokenSink::TokenSink(
  on_mistake : OnMistake,
  next_line? : (Int32) -> StringView?,
  embeddings~ : Bool = false,
) -> TokenSink {
  {
    tokens: [],
    base: 0,
    limit: 0x7fffffff,
    own: 0x7fffffff,
    line_end: 0x7fffffff,
    next_line: next_line.unwrap_or(_ => None),
    on_mistake,
    mistakes: 0,
    embedded: None,
    embeddings: None,
    record: embeddings,
    embedding: 0,
  }
}

///|
/// Record `tag` over `start..end` of the line being tokenized. Tokens must
/// come in order, must not overlap and must lie within the line.
pub fn TokenSink::push(
  self : TokenSink,
  start : Int32,
  end : Int32,
  tag : Tag,
) -> Unit {
  guard start < end else { return }
  let n = self.tokens.length()
  // The offsets the mode being run may use, relative to its slice: after
  // the last token and within the line. Checking them before adding `base`
  // keeps huge offsets from wrapping around.
  let floor = if n > 0 { self.tokens.unsafe_get(n - 1).end } else { 0 }
  let low = if floor > self.base { floor - self.base } else { 0 }
  let high = self.line_end - self.base
  let mut start = start
  let mut end = end
  if start < low || end > high {
    self.mistake("token out of order, overlapping or outside the line")
    start = if start < low { low } else { start }
    end = if end > high { high } else { end }
    guard start < end else { return }
  }
  let start = start + self.base
  let end = end + self.base
  if n > 0 {
    let last = self.tokens.unsafe_get(n - 1)
    if last.end == start && last.tag == tag {
      self.tokens.unsafe_set(n - 1, { start: last.start, end, tag, })
      return
    }
  }
  self.tokens.push({ start, end, tag, })
}

///|
/// Abort, or count the mistake and let the caller repair it.
fn TokenSink::mistake(self : TokenSink, message : String) -> Unit {
  match self.on_mistake {
    Abort => abort(message)
    Repair => self.mistakes += 1
  }
}

///|
/// How many mistakes a `Repair` sink has repaired so far.
pub fn TokenSink::mistakes(self : TokenSink) -> Int32 {
  self.mistakes
}

///|
/// The `n`th line after the current one (`n` counts from 1), or `None` past
/// the end of the document. Beyond what an embedding mode allows, it is
/// `None` too, as if the document ended there. Reading past the mode's own
/// declared lookahead is a mistake (see `TokenSink`).
pub fn TokenSink::next_line(self : TokenSink, n : Int32) -> StringView? {
  if n < 1 || n > self.own {
    self.mistake("read past the declared lookahead")
    return None
  }
  guard n <= self.limit else { return None }
  (self.next_line)(n)
}

///|
/// How many following lines the mode being run may read with `next_line`:
/// the smaller of its own declared lookahead and that of every mode
/// embedding it. A mode that can do without lookahead checks this first.
pub fn TokenSink::lookahead(self : TokenSink) -> Int32 {
  self.limit
}

///|
/// The tokens written so far.
pub fn TokenSink::tokens(self : TokenSink) -> ArrayView[Token] {
  self.tokens[:]
}

///|
/// Take the tokens written so far, leaving the sink empty.
pub fn TokenSink::take(self : TokenSink) -> Array[Token] {
  let out = self.tokens
  self.tokens = []
  self.embedded = None
  self.embeddings = None
  out
}

///|
/// The ranges of the current line that embedded languages tokenized, in
/// line offsets, in the order `embed` was called: an embed inside another
/// counts once, as the outer one. A host that embeds out of order or twice
/// over the same text gets its ranges as it wrote them; `LineFacts::new`
/// sorts and merges them. Read them before `take` or `clear`, which forget
/// them.
pub fn TokenSink::embedded(self : TokenSink) -> ArrayView[(Int32, Int32)] {
  match self.embedded {
    Some(ranges) => ranges[:]
    None => []
  }
}

///|
/// One `embed` call on the current line: the slice of the line it gave the
/// embedded tokenizer, in line offsets (empty for an empty slice), how many
/// `embed` calls it ran inside, and the tokenizer. A block of embedded text
/// continues onto the next line when its slice runs to the end of its line:
/// the next line's first call with the same tokenizer at the same depth
/// continues it.
pub struct Embedding {
  start : Int32
  end : Int32
  depth : Int32
  tokenizer : Tokenizer
}

///|
/// The `embed` calls of the current line, nested ones too, in call order
/// (an outer call before those inside it), if the sink records them (see
/// `TokenSink::new`). Read them before `take` or `clear`, which forget them.
pub fn TokenSink::embeddings(self : TokenSink) -> ArrayView[Embedding] {
  match self.embeddings {
    Some(calls) => calls[:]
    None => []
  }
}

///|
/// Forget the tokens written so far.
pub fn TokenSink::clear(self : TokenSink) -> Unit {
  self.tokens.clear()
  self.embedded = None
  self.embeddings = None
}

///|
/// How deep `TokenSink::embed` calls may nest. Real documents nest a few
/// levels (Markdown in a MoonBit `#|` block, with code fences inside it);
/// the bound only stops pathological text from exhausting the stack.
const MaxEmbeddingDepth : Int32 = 16

///|
/// Run an embedded tokenizer over `line`, a slice of the current line that
/// starts at offset `at`. Its tokens are shifted by `at`, and it may read
/// no further ahead than both it and its host declared.
///
/// `following` maps each following host line to what the embedded language
/// would see of it, such as the text after a `#|` prefix, or `None` where
/// the embedded text ends; every line after that reads as `None` too.
/// Without it the embedded tokenizer reads the host's lines unchanged.
///
/// Embeds nest at most `MaxEmbeddingDepth` deep. A deeper call leaves its
/// slice untokenized and returns `state` unchanged, so text such as a
/// Markdown fence inside a fence inside a fence, thousands of times over,
/// cannot exhaust the stack: each level of nesting is a call on every line.
pub fn TokenSink::embed(
  self : TokenSink,
  at : Int32,
  tokenizer : Tokenizer,
  line : StringView,
  state : TokenizerState,
  following? : (StringView) -> StringView?,
) -> TokenizerState {
  if self.embedding >= MaxEmbeddingDepth {
    return state
  }
  let base = self.base
  let outer = self.next_line
  // The slice starts within the host's line.
  let room = self.line_end - base
  let at = if at < 0 || at > room {
    self.mistake("embedded slice outside the line")
    if at < 0 {
      0
    } else {
      room
    }
  } else {
    at
  }
  self.base = base + at
  let start = base + at
  let end = (start + line.length()).min(self.line_end).max(start)
  if self.record {
    let call = { start, end, depth: self.embedding, tokenizer, }
    match self.embeddings {
      Some(calls) => calls.push(call)
      None => self.embeddings = Some([call])
    }
  }
  if following is Some(map) {
    self.next_line = n => {
      let mut seen = None
      for k in 1..<=n {
        guard outer(k).bind(map) is Some(view) else { return None }
        seen = Some(view)
      }
      seen
    }
  }
  if self.embedding == 0 {
    if end > start {
      match self.embedded {
        Some(ranges) => ranges.push((start, end))
        None => self.embedded = Some([(start, end)])
      }
    }
  }
  self.embedding += 1
  let next = tokenizer.tokenize_line(line, state, self)
  self.embedding -= 1
  self.base = base
  self.next_line = outer
  next
}

///|
/// Show `tokens` over `line` for tests and debugging: a token prints as
/// `[tag text]` and a gap as its bare text.
pub fn render_line(line : StringView, tokens : ArrayView[Token]) -> String {
  let out = StringBuilder()
  let mut pos = 0
  for token in tokens {
    out.write_view(line[pos:token.start])
    out.write_char('[')
    out.write_object(token.tag)
    out.write_char(' ')
    out.write_view(line[token.start:token.end])
    out.write_char(']')
    pos = token.end
  }
  out.write_view(line[pos:])
  out.to_string()
}

///|
/// Render a whole document, one numbered line per source line.
pub fn render(text : String, tokens : ArrayView[Array[Token]]) -> String {
  let out = StringBuilder()
  for i, line in lines(text) {
    out.write_string("\{i + 1}|")
    out.write_string(render_line(line, tokens[i][:]))
    out.write_char('\n')
  }
  out.to_string()
}

///|
/// The visual width and length of `line`'s leading spaces and tabs, with tab
/// stops every `tab_size` columns. Tab-aware columns are a helper for modes
/// that need them, not part of the line contract.
pub fn leading_whitespace(
  line : StringView,
  tab_size~ : Int32 = 4,
) -> (Int32, Int32) {
  let mut column = 0
  for i in 0..<line.length() {
    match line[i] {
      ' ' => column += 1
      '\t' => column += tab_size - column % tab_size
      _ => return (column, i)
    }
  }
  (column, line.length())
}
