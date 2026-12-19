// The functional and Lisp-family languages, compared with CodeMirror as in
// `compare_test.mbt`. The differences are reviewed in each language's
// `portable/syntax/<language>/README.md`.

///|
/// Compare `language` on its sample in `all_cases`.
fn compare_case(it : @test.Test, language : String) -> Unit raise {
  guard all_cases.iter().find_first(case => case.0 == language) is Some(case) else {
    fail("no golden sample for \{language}")
  }
  it.write(compare(language, case.1))
  it.snapshot(filename="compare-\{language}.txt")
}

///|
test "compare/haskell" (it : @test.Test) {
  compare_case(it, "haskell")
}

///|
test "compare/haskell-literate" (it : @test.Test) {
  compare_case(it, "haskell-literate")
}

///|
test "compare/elm" (it : @test.Test) {
  compare_case(it, "elm")
}

///|
test "compare/mllike" (it : @test.Test) {
  compare_case(it, "mllike")
}

///|
test "compare/fsharp" (it : @test.Test) {
  compare_case(it, "fsharp")
}

///|
test "compare/sml" (it : @test.Test) {
  compare_case(it, "sml")
}

///|
test "compare/ml" (it : @test.Test) {
  compare_case(it, "ml")
}

///|
test "compare/erlang" (it : @test.Test) {
  compare_case(it, "erlang")
}

///|
test "compare/clojure" (it : @test.Test) {
  compare_case(it, "clojure")
}

///|
test "compare/scheme" (it : @test.Test) {
  compare_case(it, "scheme")
}

///|
test "compare/commonlisp" (it : @test.Test) {
  compare_case(it, "commonlisp")
}

///|
test "compare/julia" (it : @test.Test) {
  compare_case(it, "julia")
}

///|
test "compare/r" (it : @test.Test) {
  compare_case(it, "r")
}
