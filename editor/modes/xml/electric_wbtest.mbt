///|
test "xml electric input matcher agrees with mode.electric_input" {
  let mode = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("xml"))
  let ei = mode.electric_input.unwrap()
  let cases = [
    ("", false),
    ("</>", false),
    ("</div>", true),
    ("  <div></div:ns_1>", true),
    ("</a >", true),
    ("</ >", true),
    ("</\u{00A0}x>", true),
    ("</div> ", false),
    ("</a-b>", false),
    ("<div/>", false),
    ("foo</bar>", true),
    ("<a/></b:1>", true),
  ]
  for entry in cases {
    let (s, expected) = entry
    assert_eq(is_electric_input(s), expected, msg=s)
    assert_eq(ei.matches(s), expected, msg=s)
  }
}
