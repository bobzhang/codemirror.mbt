///|
extern "js" fn regexp_test(source : String, text : String) -> Bool =
  #|(source, text) => new RegExp(source).test(text)

///|
test "electric: matches agrees with its regular expression in JavaScript" {
  let tables = [
    @syntax.Electric::new(words=["}", "else", "end"]),
    @syntax.Electric::new(words=["(.)", "a|b", "$x"]),
    @syntax.Electric::new(chars="{}):", words=["}"], patterns=[
      (
        "^\\s*case .*:$",
        before => {
          let text = before.trim_start()
          text.has_prefix("case ") && text.has_suffix(":")
        },
      ),
    ]),
  ]
  let samples = [
    "", "}", "  }", "\t}", "\u{A0}}", "\u{3000}else", "\u{FEFF}end", "} ", "x}",
    "else", "elsex", " end", "(.)", "(x)", "a|b", "a", "$x", "case 1:", "  case x: y:",
    "case 1", "\n}", "\u{2028}else",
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
