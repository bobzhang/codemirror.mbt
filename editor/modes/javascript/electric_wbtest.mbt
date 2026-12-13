///|
test "javascript electric input matcher agrees with mode.electric_input" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("javascript"),
  )
  let ei = mode.electric_input.unwrap()
  let cases = [
    ("", false),
    ("{", true),
    ("}", true),
    ("{}", false),
    ("  \t\u{00A0}{", true),
    ("  default:", true),
    ("  default: ", false),
    ("case :", true),
    ("  case 1:", true),
    ("  case a:b:", true),
    ("  case 1", false),
    ("  case a\nb:", false),
    ("  case a\rb:", false),
    ("  case a\u{2028}b:", false),
    ("  case a\u{2029}b:", false),
    ("x {", false),
  ]
  for entry in cases {
    let (s, expected) = entry
    assert_eq(is_electric_input(s), expected, msg=s)
    assert_eq(ei.matches(s), expected, msg=s)
  }
}
