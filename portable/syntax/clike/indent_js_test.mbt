///|
extern "js" fn regexp_test(source : String, text : String) -> Bool =
  #|(source, text) => new RegExp(source).test(text)

///|
test "electric input agrees with upstream's regular expressions" {
  let samples = [
    "", "{", "}", "{}", "  }", "\t{}", "{ }", "}}", "x}", "case 1:", "  case x: y:",
    "case :", "case:", "case 1", "  case \"a\":", "casex 1:", "default:", "  default:",
    "default :", "defaults:", "\u{A0}case 1:", "case 1\u{2028}:", "\u{2028}}", "case 1:\n",
    "\ncase 1:",
  ]
  for
    dialect in [
      @clike.C,
      @clike.Cpp,
      @clike.Java,
      @clike.CSharp,
      @clike.ObjectiveC,
      @clike.ObjectiveCpp,
      @clike.NesC,
      @clike.Squirrel,
      @clike.Dart,
      @clike.Kotlin,
      @clike.Scala,
      @clike.Glsl,
      @clike.Ceylon,
    ] {
    let electric = @clike.mode(dialect)
      .tokenizer()
      .indentation()
      .unwrap()
      .electric()
    assert_eq(electric.chars(), "")
    let source = electric.regexp_source().unwrap()
    // clike.js's `electricInput`, which depends on `indentSwitch`.
    let upstream = match dialect {
      Kotlin | Scala | Glsl | Ceylon => "^\\s*[{}]$"
      _ => "^\\s*(?:case .*?:|default:|\\{\\}?|\\})$"
    }
    for sample in samples {
      let expected = regexp_test(upstream, sample)
      assert_eq(electric.matches(sample), expected, msg=sample.escape())
      assert_eq(regexp_test(source, sample), expected, msg=sample.escape())
    }
  }
}
