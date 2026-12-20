///|
extern "js" fn regexp_test(source : String, text : String) -> Bool =
  #|(source, text) => new RegExp(source).test(text)

///|
test "electric input agrees with upstream's regular expression" {
  let samples = [
    "", "{", "}", "{}", "  }", "\t{", "{ }", "}}", "x}", "case 1:", "  case x: y:",
    "case :", "case:", "case 1", "  case \"a\":", "casex 1:", "default:", "  default:",
    "default :", "defaults:", "\u{A0}case 1:", "case 1\u{2028}:", "\u{2028}}", "case 1:\n",
    "\ncase 1:", "\u{3000}{",
  ]
  // javascript.js's `electricInput`.
  let upstream = "^\\s*(?:case .*?:|default:|\\{|\\})$"
  for
    dialect in [
      @javascript.JavaScript,
      @javascript.TypeScript,
      @javascript.Json,
      @javascript.JsonLd,
    ] {
    let electric = @javascript.mode(dialect~)
      .tokenizer()
      .indentation()
      .unwrap()
      .electric()
    assert_eq(electric.chars(), "")
    let source = electric.regexp_source().unwrap()
    for sample in samples {
      let expected = regexp_test(upstream, sample)
      assert_eq(electric.matches(sample), expected, msg=sample.escape())
      assert_eq(regexp_test(source, sample), expected, msg=sample.escape())
    }
  }
}
