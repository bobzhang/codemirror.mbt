///|
test "ElectricInput::of matches on every target" {
  let ei = @mode.ElectricInput::of("^\\s*\\}$", s => {
    let mut i = 0
    while i < s.length() && s.code_unit_at(i) == ' ' {
      i += 1
    }
    i + 1 == s.length() && s.code_unit_at(i) == '}'
  })
  assert_true(ei.matches("}"))
  assert_true(ei.matches("   }"))
  assert_false(ei.matches("x}"))
  assert_false(ei.matches("} "))
}

///|
test "to_lower and str_slice work across targets" {
  assert_eq(@mode.to_lower("AbC-XYZ"), "abc-xyz")
  assert_eq(@mode.to_lower("İ"), "i\u{307}")
  assert_eq(@mode.to_lower("ΑΣ ΟΣΑ"), "ας οσα")
  assert_eq(@mode.str_slice("abcdef", 1, 4), "bcd")
  assert_eq(@mode.str_slice("abcdef", -3, 6), "def")
  assert_eq(@mode.str_slice("abcdef", 4, 2), "")
}
