// The scripting languages' native modes against CodeMirror's, as in
// `compare_test.mbt`. Each difference is reviewed in the README of the
// language's package under `portable/syntax`.

///|
fn compare_case(it : @test.Test, language : String) -> Unit raise {
  for case in @corpus.all_cases {
    let (name, source) = case
    if name == language {
      it.write(compare(language, source))
      it.snapshot(filename="compare-\{language}.txt")
      return
    }
  }
  fail("no golden sample for \{language}")
}

///|
test "compare/python" (it : @test.Test) {
  compare_case(it, "python")
}

///|
test "compare/shell" (it : @test.Test) {
  compare_case(it, "shell")
}

///|
test "compare/ruby" (it : @test.Test) {
  compare_case(it, "ruby")
}

///|
test "compare/lua" (it : @test.Test) {
  compare_case(it, "lua")
}

///|
test "compare/perl" (it : @test.Test) {
  compare_case(it, "perl")
}

///|
test "compare/php" (it : @test.Test) {
  compare_case(it, "php")
}

///|
/// Every scripting mode tokenizes every golden sample, of any language,
/// without overlapping or out-of-range tokens.
test "scripting modes survive every sample" {
  for language in ["python", "shell", "ruby", "lua", "perl", "php"] {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for case in @corpus.all_cases {
      let (_, source) = case
      let texts = @syntax.lines(source)
      for i, tokens in tokenizer.tokenize(source) {
        let mut last = 0
        for token in tokens {
          assert_true(token.start >= last && token.end <= texts[i].length())
          last = token.end
        }
      }
    }
  }
}
