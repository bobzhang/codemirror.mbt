///|
/// CSS's indentation as rules: brackets, plus a property's value or an
/// at-rule's prelude carried on to the next line one level in. Lines inside
/// a block comment, or a string continued by a backslash, are left as they
/// are. Typing `{`, `}`, `)` or `]` alone on a line re-indents it.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    continuing=state => state.stack is More(Value | Prelude, ..),
    // `@media a and` / `(b) {`: the block is the at-rule's.
    statement_blocks=true,
    literal=state => {
      if state.comment || state.string != 0 {
        Some(Pass)
      } else {
        None
      }
    },
    // A `{` on its own line after an at-rule goes back to the at-rule's
    // level; typing a closer alone dedents the line.
    electric=@syntax.Electric::new(words=["{", "}", ")", "]"]),
  )
}
