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
struct TokenSink {
  mut tokens : Array[Token]
  mut base : Int32
  mut limit : Int32
  mut next_line : (Int32) -> StringView?
}

///|
/// An empty sink. `next_line(n)` answers lookahead requests; without it the
/// current line is treated as the last one.
pub fn TokenSink::new(next_line? : (Int32) -> StringView?) -> TokenSink {
  {
    tokens: [],
    base: 0,
    limit: 0x7fffffff,
    next_line: next_line.unwrap_or(_ => None),
  }
}

///|
/// Record `tag` over `start..end` of the line being tokenized. Tokens must
/// come in order and must not overlap.
pub fn TokenSink::push(
  self : TokenSink,
  start : Int32,
  end : Int32,
  tag : Tag,
) -> Unit {
  guard start < end else { return }
  let start = start + self.base
  let end = end + self.base
  let n = self.tokens.length()
  if n > 0 {
    let last = self.tokens.unsafe_get(n - 1)
    guard start >= last.end else { abort("tokens out of order or overlapping") }
    if last.end == start && last.tag == tag {
      self.tokens.unsafe_set(n - 1, { start: last.start, end, tag, })
      return
    }
  }
  self.tokens.push({ start, end, tag, })
}

///|
/// The `n`th line after the current one (`n` counts from 1), or `None` past
/// the end of the document. Reading past the declared lookahead aborts.
pub fn TokenSink::next_line(self : TokenSink, n : Int32) -> StringView? {
  guard n >= 1 && n <= self.limit else {
    abort("read past the declared lookahead")
  }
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
  out
}

///|
/// Forget the tokens written so far.
pub fn TokenSink::clear(self : TokenSink) -> Unit {
  self.tokens.clear()
}

///|
/// Run an embedded tokenizer over `line`, a slice of the current line that
/// starts at offset `at`. Its tokens are shifted by `at`, and it may read
/// no further ahead than both it and its host declared.
///
/// `following` maps each following host line to what the embedded language
/// would see of it, such as the text after a `#|` prefix, or `None` where
/// the embedded text ends; every line after that reads as `None` too.
/// Without it the embedded tokenizer reads the host's lines unchanged.
pub fn TokenSink::embed(
  self : TokenSink,
  at : Int32,
  tokenizer : Tokenizer,
  line : StringView,
  state : TokenizerState,
  following? : (StringView) -> StringView?,
) -> TokenizerState {
  let base = self.base
  let outer = self.next_line
  self.base = base + at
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
  let next = tokenizer.tokenize_line(line, state, self)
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
