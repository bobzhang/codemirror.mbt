///|
test "rust electric input matcher agrees with mode.electric_input" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("rust"),
  )
  let ei = mode.electric_input.unwrap()
  let cases = [
    ("", false),
    ("}", true),
    ("  \t\u{00A0}}", true),
    ("\n}", true),
    ("]", false),
    ("  } ", false),
    ("}}", false),
    ("x}", false),
  ]
  for entry in cases {
    let (s, expected) = entry
    assert_eq(is_electric_input(s), expected, msg=s)
    assert_eq(ei.matches(s), expected, msg=s)
  }
}
