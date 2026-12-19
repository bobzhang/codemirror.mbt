///|
extern "js" fn regexp_test(source : String, text : String) -> Bool =
  #|(source, text) => new RegExp(source).test(text)

///|
test "electric: matches agrees with its regular expression in JavaScript" {
  let tables = [
    @syntax.Electric::new(patterns=[("^\\\\1$", s => s == "\\1")]),
    @syntax.Electric::new(words=["}", "else", "end"]),
    @syntax.Electric::new(words=["(.)", "a|b", "$x"]),
    @syntax.Electric::new(chars="{}):", words=["}"], patterns=[
      ("^\\s*case [0-9]+:$", case_label),
    ]),
  ]
  let samples = [
    "", "}", "  }", "\t}", "\u{A0}}", "\u{3000}else", "\u{FEFF}end", "} ", "x}",
    "else", "elsex", " end", "(.)", "(x)", "a|b", "a", "$x", "case 1:", "  case x: y:",
    "case 1", "\n}", "\u{2028}else", "\u{A0}case 12:", "case \u{2028}:", "case 1\u{2028}:",
    "\\1", "\u{2003}\u{205F}}",
  ]
  for electric in tables {
    let source = electric.regexp_source().unwrap()
    for sample in samples {
      assert_eq(
        electric.matches(sample),
        regexp_test(source, sample),
        msg="\{source} on \{sample.escape()}",
      )
    }
  }
}
