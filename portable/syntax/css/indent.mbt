///|
/// CodeMirror 5's CSS indentation: each open context (a block, a property's
/// value, an at-rule's prelude, parentheses, an interpolation) indents one
/// unit past the line that opened it. The state holds those columns,
/// innermost first, beside the lexical stack; an attribute selector's
/// brackets, which CodeMirror does not track, take a column but are
/// skipped when answering.
fn indenter() -> @syntax.Indenter[State, @list.List[Int32]] {
  @syntax.Indenter::new(
    initial=_ => @list.List([]),
    advance=(columns, _, facts, after, config) => {
      let depth = columns.length()
      let kept = imin(after.stack.length() - after.opened, depth)
      let opened = after.stack.length() - kept
      if kept == depth && opened == 0 {
        return columns
      }
      let mut next = columns.drop(depth - kept)
      for _ in 0..<opened {
        next = next.prepend(facts.indent + config.unit)
      }
      next
    },
    suggest=(columns, state, target, config) => {
      let frames = []
      let mut rest = columns
      for ctx in state.stack {
        guard rest is More(column, tail~) else { break }
        rest = tail
        if !(ctx is Attr) {
          frames.push((ctx, column))
        }
      }
      let first = if target.after.length() > 0 { target.after[0] } else { 0 }
      Column(suggest(frames, first, config))
    },
    electric=@syntax.Electric::new(chars="}"),
  )
}

///|
fn imin(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// CodeMirror's `indent`: the innermost context's column, except that a
/// closing `}` resumes its block's parent, `)` or an at-rule's `{` dedents
/// one unit, and a value is closed by `}` and `)`.
fn suggest(
  frames : Array[(Ctx, Int32)],
  first : UInt16,
  config : @syntax.IndentConfig,
) -> Int32 {
  guard frames.length() > 0 else { return config.base }
  let mut at = 0
  let column = frames[0].1
  if frames[0].0 is Value && (first == '}' || first == ')') {
    at = 1
  }
  guard at < frames.length() else { return column }
  let parent = if at + 1 < frames.length() {
    frames[at + 1].1
  } else {
    config.base
  }
  match (frames[at].0, first) {
    (Block | Interp, '}') => parent
    (Parens(_), ')') | (Prelude, '{') => {
      let dedented = frames[at].1 - config.unit
      if dedented < 0 {
        0
      } else {
        dedented
      }
    }
    _ => column
  }
}
