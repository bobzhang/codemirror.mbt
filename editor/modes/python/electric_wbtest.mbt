///|
test "python electric input matcher agrees with mode.electric_input" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python"),
  )
  let ei = mode.electric_input.unwrap()
  let cases = [
    ("", false),
    ("}", true),
    ("]", true),
    (")", true),
    ("  else:", true),
    ("  elif ", true),
    ("  except ", true),
    ("  finally:", true),
    ("  elif:", false),
    ("  except:", false),
    ("  else: ", false),
    ("\t\u{00A0}finally:", true),
    ("x else:", false),
  ]
  for entry in cases {
    let (s, expected) = entry
    assert_eq(is_electric_input(s), expected, msg=s)
    assert_eq(ei.matches(s), expected, msg=s)
  }
}
