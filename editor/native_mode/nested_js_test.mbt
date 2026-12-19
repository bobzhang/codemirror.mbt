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
