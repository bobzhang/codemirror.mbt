///|
test "clike electric input matchers agree with mode.electric_input" {
  let c_mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-csrc"),
  )
  let scala_mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-scala"),
  )
  let switch_ei = c_mode.electric_input.unwrap()
  let brace_ei = scala_mode.electric_input.unwrap()
  let switch_cases = [
    ("", false),
    ("{", true),
    ("{}", true),
    ("}", true),
    ("  \t\u{00A0}{}", true),
    ("  default:", true),
    ("case :", true),
    ("  case 1:", true),
    ("  case a:b:", true),
    ("  case a\nb:", false),
    ("  case a\u{2028}b:", false),
    ("  { }", false),
    ("x}", false),
  ]
  for entry in switch_cases {
    let (s, expected) = entry
    assert_eq(is_electric_switch(s), expected, msg=s)
    assert_eq(switch_ei.matches(s), expected, msg=s)
  }
  let brace_cases = [
    ("", false),
    ("{", true),
    ("}", true),
    ("  \t\u{00A0}}", true),
    ("{}", false),
    ("  default:", false),
    ("  case 1:", false),
    ("x}", false),
  ]
  for entry in brace_cases {
    let (s, expected) = entry
    assert_eq(is_electric_brace(s), expected, msg=s)
    assert_eq(brace_ei.matches(s), expected, msg=s)
  }
}
