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
        "^\\s*case [0-9]+:$",
        before => {
          let mut i = 0
          while i < before.length() && js_space(before[i]) {
            i += 1
          }
          let text = before[i:]
          guard text.has_prefix("case ") && text.has_suffix(":") else {
            return false
          }
          let digits = text[5:text.length() - 1]
          digits.length() > 0 && digits.iter().all(c => c is ('0'..<='9'))
        },
      ),
    ]),
  ]
  let samples = [
    "", "}", "  }", "\t}", "\u{A0}}", "\u{3000}else", "\u{FEFF}end", "} ", "x}",
    "else", "elsex", " end", "(.)", "(x)", "a|b", "a", "$x", "case 1:", "  case x: y:",
    "case 1", "\n}", "\u{2028}else", "\u{A0}case 12:", "case \u{2028}:", "case 1\u{2028}:",
    "\u{2003}\u{205F}}",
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

///|
/// JavaScript's `\s`, for the test's own predicate.
fn js_space(c : UInt16) -> Bool {
  c is ('\t' | '\n' | '\u{0B}' | '\u{0C}' | '\r' | ' ' | '\u{A0}' | '\u{1680}') ||
  c is ('\u{2000}'..<='\u{200A}') ||
  c
  is ('\u{2028}'
  | '\u{2029}'
  | '\u{202F}'
  | '\u{205F}'
  | '\u{3000}'
  | '\u{FEFF}')
}
