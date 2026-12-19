///|
/// Literate Haskell as a `Mode[State]`. Code is either a Bird-style line
/// that starts with `>`, or a line between `\begin{code}` and `\end{code}`.
/// Everything else is prose, styled as a comment. Code lines run the
/// Haskell mode, whose state carries over the prose between them. Each mode
/// builds its own Haskell tokenizer.
pub fn mode() -> @syntax.Mode[State] {
  let haskell = @haskell.mode().tokenizer()
  @syntax.Mode::new(
    "haskell-literate",
    initial={ latex_code: false, haskell: haskell.initial, },
    tokenize_line=(line, state, sink) => {
      tokenize_line(haskell, line, state, sink)
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// Inside `\begin{code}`.
  latex_code : Bool
  /// The embedded Haskell state.
  haskell : @syntax.TokenizerState
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
fn tokenize_line(
  haskell : @syntax.Tokenizer,
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  if state.latex_code {
    if line.has_prefix("\\end{code}") {
      sink.push(0, n, meta)
      return { ..state, latex_code: false, }
    }
    let haskell = sink.embed(0, haskell, line, state.haskell)
    return { ..state, haskell, }
  }
  if line.has_prefix("\\begin{code}") {
    sink.push(0, n, meta)
    return { ..state, latex_code: true, }
  }
  if line is ['>', ..] {
    sink.push(0, 1, meta)
    // The bird track stands for a space: `> f x` has `f` at column 0.
    let at = if line is [_, ' ', ..] { 2 } else { 1 }
    let haskell = sink.embed(at, haskell, line[at:], state.haskell)
    return { ..state, haskell, }
  }
  sink.push(0, n, comment)
  state
}
