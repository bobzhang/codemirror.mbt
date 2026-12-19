// Multiplexing modes exist only on the JavaScript backend.

///|
test "a native mode nested in another keeps its state across lines" {
  // JavaScript between << and >>, starting mid-line: the comment it opens
  // on the first line goes on until the second closes it.
  let config = @mode.ModeConfig::new()
  let inner = @mode.get_mode(config, spec("javascript"))
  @mode.define_mode("native-in-text", (_, _) => {
    @mode.multiplexing_mode(@mode.null_mode(), [
      @mode.InnerMode::new(Lit("<<"), close=Lit(">>"), inner),
    ])
  })
  let session = @headless.Session::new(
    "text <<let x = 1; /* open\nstill comment */ y>> after",
    mode=@mode.ModeSpec::new("native-in-text"),
  )
  let styles = shown(session)
  debug_inspect(
    (styles[0][7:10].to_owned(), styles[0][20:25].to_owned()),
    content=(
      #|(
      #|  [Some("keyword"), Some("keyword"), Some("keyword")],
      #|  [
      #|    Some("comment"),
      #|    Some("comment"),
      #|    Some("comment"),
      #|    Some("comment"),
      #|    Some("comment"),
      #|  ],
      #|)
    ),
  )
  // Still a comment on the next line, and plain again after `>>`.
  assert_true(styles[1][0:16].iter().all(s => s == Some("comment")))
  assert_true(styles[1][17:18].iter().all(s => s == Some("variable")))
  assert_true(styles[1][21:].iter().all(s => s is None))
  session.dispose()
}

///|
test "a native mode handed the rest of a line measures the whole line" {
  let seen = []
  let indenter = @syntax.Indenter::new(
    initial=_ => (),
    advance=(_, _, facts, _, _) => {
      let parts = facts.structural().map(p => "\{p.0}@\{facts.column(p.0)}")
      seen.push("indent \{facts.indent}: \{parts.collect()}")
    },
    suggest=(_, _, _, _) => Default,
  )
  let inner = @native_mode.mode(braces().with_indenter(indenter).tokenizer())
  let mode = @mode.multiplexing_mode(@mode.null_mode(), [
    @mode.InnerMode::new(Lit("<<"), close=Lit(">>"), inner),
  ])
  let doc = @model.Doc::new("  ab\t<<{ (>> z\nnext")
  doc.set_mode(mode)
  assert_true(mode.exact_indent)
  ignore(@model.exact_state_before(doc, highlight_config(), 1))
  // The tab after `ab` reaches column 8: `{` sits at column 10, not at the
  // inner text's 0, and the line's own indentation counts.
  inspect(
    seen,
    content=(
      #|[indent 2: [7@10, 9@12]]
    ),
  )
}

///|
test "a multiplexing mode routes decisions as it routes indentation" {
  let inner = @native_mode.mode(
    braces().with_indenter(@syntax.BracketRules::new().indenter()).tokenizer(),
  )
  let mode = @mode.multiplexing_mode(@mode.null_mode(), [
    @mode.InnerMode::new(Lit("<<"), close=Lit(">>"), inner),
  ])
  let doc = @model.Doc::new("<<f {\nx\n}>>\ny")
  doc.set_mode(mode)
  let decide = (n : Int32) => {
    @model.exact_state_before(doc, highlight_config(), n).indent_decision(
      "", "", 4,
    )
  }
  // Inside the inner mode: its answer. Outside: the outer mode does not
  // indent, so Pass, as `indent` answers.
  assert_eq(decide(1), Some(Column(2)))
  assert_eq(decide(3), Some(Pass))
  inspect(indent_all(doc), content="<<f {\n  x\n}>>\ny")
}
