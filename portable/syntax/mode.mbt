///|
/// A language as a pure line function over its own immutable state.
///
/// `tokenize_line(line, state, sink)` writes the tokens of `line` to `sink`
/// and returns the state at the start of the next line. It must not mutate
/// `state`, and it must return equal states for equal inputs: equal states
/// mean the rest of the document tokenizes the same way. Configuration such
/// as a dialect is fixed when the `Mode` is built and never lives in `S`.
///
/// `lookahead` is how many following lines `tokenize_line` may read through
/// `TokenSink::next_line`. A line's tokens may then depend on up to
/// `lookahead` lines after it, so after an edit the caller re-tokenizes from
/// `lookahead` lines above the first changed line.
pub struct Mode[S] {
  name : String
  initial : S
  lookahead : Int32
  tokenize_line : (StringView, S, TokenSink) -> S
  // The indenter, waiting for the lookup from interned ids to states that
  // only `Mode::tokenizer` has.
  priv indentation : (((TokenizerState) -> S) -> Indentation)?
  // The indentation rules, waiting for the same lookup.
  priv rules : (((TokenizerState) -> S) -> IndentRules[TokenizerState])?
  priv folding : ReadOnlyArray[FoldRule]
}

///|
pub fn[S] Mode::new(
  name : String,
  initial~ : S,
  lookahead~ : Int32 = 0,
  tokenize_line~ : (StringView, S, TokenSink) -> S,
) -> Mode[S] {
  guard lookahead >= 0 else { abort("negative lookahead") }
  {
    name,
    initial,
    lookahead,
    tokenize_line,
    indentation: None,
    rules: None,
    folding: [],
  }
}

///|
/// The mode with `indenter` as its indentation, replacing any indenter or
/// rules it had. The tokenizer built from it carries the indenter with its
/// state type erased: see `Tokenizer::indentation`.
pub fn[S, I] Mode::with_indenter(
  self : Mode[S],
  indenter : Indenter[S, I],
) -> Mode[S] {
  {
    ..self,
    indentation: Some(lookup => Indentation::erase(indenter, lookup)),
    rules: None,
  }
}

///|
/// The mode with `rules` as its indentation, replacing any indenter or
/// rules it had. The tokenizer built from it indents with them:
/// see `Tokenizer::indent`.
pub fn[S] Mode::with_indent_rules(
  self : Mode[S],
  rules : IndentRules[S],
) -> Mode[S] {
  { ..self, indentation: None, rules: Some(lookup => rules.map_state(lookup)), }
}

///|
/// The state at the start of a line, as an opaque small integer. Two states
/// of the same `Tokenizer` are equal exactly when the mode's states are.
#derive(Eq, Hash, Compare, Debug)
struct TokenizerState(Int32)

///|
pub impl Show for TokenizerState with fn output(self, logger) {
  logger.write_string("#")
  logger.write_object(self.0)
}

///|
/// A mode with its state type erased, as `Registry::tokenizer` returns it.
pub struct Tokenizer {
  name : String
  lookahead : Int32
  initial : TokenizerState
  priv run : (StringView, TokenizerState, TokenSink) -> TokenizerState
  priv count : () -> Int32
  priv indentation : Indentation?
  priv rules : IndentRules[TokenizerState]?
  priv folding : ReadOnlyArray[FoldRule]
}

///|
/// Erase the state type of `mode`. Each state the mode returns is interned
/// in a table owned by the new tokenizer, so equal states get the same id.
/// The table only grows: it holds every distinct state seen so far, and it
/// is freed with the tokenizer. A long-lived editor should give each
/// document its own tokenizer, as `Registry::tokenizer` does, rather than
/// share one for good.
pub fn[S : Eq + Hash] Mode::tokenizer(self : Mode[S]) -> Tokenizer {
  let ids : Map[S, Int32] = Map([])
  let states : Array[S] = []
  fn intern(state : S) -> TokenizerState {
    match ids.get(state) {
      Some(id) => TokenizerState(id)
      None => {
        let id = states.length()
        states.push(state)
        ids[state] = id
        TokenizerState(id)
      }
    }
  }

  let tokenize_line = self.tokenize_line
  let indentation = self.indentation.map(erase => erase(id => states[id.0]))
  let rules = self.rules.map(erase => erase(id => states[id.0]))
  {
    name: self.name,
    lookahead: self.lookahead,
    initial: intern(self.initial),
    run: (line, state, sink) => {
      let before = states[state.0]
      let after = tokenize_line(line, before, sink)
      // Most lines leave the state as it was: skip the hash lookup.
      if physical_equal(after, before) || after == before {
        state
      } else {
        intern(after)
      }
    },
    count: () => states.length(),
    indentation,
    rules,
    folding: self.folding,
  }
}

///|
/// Tokenize one line from `state`, writing its tokens to `sink`, and return
/// the state at the start of the next line.
pub fn Tokenizer::tokenize_line(
  self : Tokenizer,
  line : StringView,
  state : TokenizerState,
  sink : TokenSink,
) -> TokenizerState {
  let limit = sink.limit
  let own = sink.own
  let line_end = sink.line_end
  sink.limit = if self.lookahead < limit { self.lookahead } else { limit }
  sink.own = self.lookahead
  // An embedded line ends no later than its host's.
  let end = sink.base + line.length()
  sink.line_end = if end < line_end { end } else { line_end }
  let next = (self.run)(line, state, sink)
  sink.limit = limit
  sink.own = own
  sink.line_end = line_end
  next
}

///|
/// The language's indentation, if its mode has an indenter
/// (`Mode::with_indenter`). Its states read this tokenizer's states.
pub fn Tokenizer::indentation(self : Tokenizer) -> Indentation? {
  self.indentation
}

///|
/// The language's indentation rules, if its mode has them
/// (`Mode::with_indent_rules`): `Tokenizer::indent` answers by them.
pub fn Tokenizer::indent_rules(
  self : Tokenizer,
) -> IndentRules[TokenizerState]? {
  self.rules
}

///|
/// How many distinct states this tokenizer has interned.
pub fn Tokenizer::state_count(self : Tokenizer) -> Int32 {
  (self.count)()
}

///|
/// Tokenize `lines` from `state`. Returns the tokens of each line and the
/// state at the start of each line, plus one for the end. The mode's
/// mistakes are handled as `on_mistake` says.
pub fn Tokenizer::tokenize_lines(
  self : Tokenizer,
  lines : ArrayView[StringView],
  on_mistake : OnMistake,
  state~ : TokenizerState = self.initial,
) -> (Array[Array[Token]], Array[TokenizerState]) {
  let mut current = 0
  let sink = TokenSink::new(on_mistake, next_line=n => lines.get(current + n))
  let tokens = Array(capacity=lines.length())
  let states = Array(capacity=lines.length() + 1)
  let mut state = state
  states.push(state)
  for i, line in lines {
    current = i
    state = self.tokenize_line(line, state, sink)
    tokens.push(sink.take())
    states.push(state)
  }
  (tokens, states)
}

///|
/// Tokenize a whole document, split with `lines`, for tests and tools: it
/// aborts on a mode's mistakes. An editor uses `tokenize_lines` or
/// `tokenize_line` with `OnMistake::Repair`.
pub fn Tokenizer::tokenize(
  self : Tokenizer,
  text : String,
) -> Array[Array[Token]] {
  self.tokenize_lines(lines(text)[:], Abort).0
}

///|
/// Split `text` at LF, CRLF and CR. A trailing line break gives a final
/// empty line, so the result is never empty.
pub fn lines(text : String) -> Array[StringView] {
  let out = []
  let mut start = 0
  let n = text.length()
  for i = 0; i < n; {
    let c = text.unsafe_get(i)
    if c == '\n' || c == '\r' {
      out.push(text.unsafe_view(start~, end=i))
      let next = if c == '\r' && i + 1 < n && text.unsafe_get(i + 1) == '\n' {
        i + 2
      } else {
        i + 1
      }
      start = next
      continue next
    }
    continue i + 1
  }
  out.push(text.unsafe_view(start~, end=n))
  out
}

///|
pub extend TokenizerState with Show::{to_string}
