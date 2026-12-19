///|
test "expression_follows agrees with the lexer for every keyword" {
  let disagree = []
  for group in special_groups {
    for word in group.0 {
      // Where an expression may start, as in an embedded expression.
      let line = word + " /a/"
      let sink = @syntax.TokenSink::new(Repair)
      ignore(run(JavaScript, line, 0, paren, sink))
      let at = word.length() + 1
      let lexed = sink
        .tokens()
        .iter()
        .any(t => t.start == at && t.tag == regexp)
      if lexed != expression_follows(word) {
        disagree.push(word)
      }
    }
  }
  debug_inspect(disagree, content="[]")
  // `of` is a name where an expression may start, and so is `name`.
  debug_inspect(
    ["of", "else", "do", "typeof", "this", "name"].map(w => {
      expression_follows(w)
    }),
    content=(
      #|[false, true, true, true, false, false]
    ),
  )
}
