///|
/// CodeMirror 5's Rust indentation, a simple mode's: every `(`, `[` or `{`
/// pushes the column one unit past the line it is on, and every `)`, `]` or
/// `}` pops the latest column, whatever bracket opened it. A line goes to
/// the latest column, one column further down for each closer that starts
/// it. The state holds those columns, latest first.
///
/// `BracketRules` does not reproduce this: it pairs a closer with the
/// opener of its own kind, and puts a line of closers at the line that
/// opened them rather than at the column the stack keeps below them.
fn indenter() -> @syntax.Indenter[State, @list.List[Int32]] {
  @syntax.Indenter::new(
    initial=_ => @list.List([]),
    advance=(columns, _, facts, _, config) => {
      let mut next = columns
      // An attribute's own brackets are meta: `#[` opens one, as upstream
      // counts it when the attribute does not close on its line.
      for unit in facts.structural(types=[Punctuation, Meta]) {
        match unit.1 {
          '(' | '[' | '{' => next = next.prepend(facts.indent + config.unit)
          ')' | ']' | '}' => if next is More(_, tail~) { next = tail }
          _ => ()
        }
      }
      next
    },
    suggest=(columns, state, target, config) => {
      match state {
        // Upstream's `dontIndentStates`: inside a block comment, pass.
        Comment(_) => Pass
        // Inside a string no closer dedents.
        Text(_) => Column(latest(columns, config))
        Code => {
          // Only closers right next to each other dedent, as upstream
          // matches its closer rule again from the end of the last one.
          let after = target.after
          let mut rest = columns
          let mut i = 0
          while i < after.length() && after[i] is (')' | ']' | '}') {
            if rest is More(_, tail~) {
              rest = tail
            }
            i += 1
          }
          Column(latest(rest, config))
        }
      }
    },
    electric=@syntax.Electric::new(words=["}"]),
  )
}

///|
/// The latest column, or the base when no bracket is open.
fn latest(columns : @list.List[Int32], config : @syntax.IndentConfig) -> Int32 {
  match columns {
    More(column, ..) => column
    Empty => config.base
  }
}
