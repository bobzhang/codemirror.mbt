// The science, scripting-tool and query languages' native modes against
// CodeMirror's, as in `compare_test.mbt`. Each difference is reviewed in the
// README of the language's package under `portable/syntax`.

///|
fn compare_science(it : @test.Test, language : String) -> Unit raise {
  for case in all_cases {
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
test "compare/mathematica" (it : @test.Test) {
  compare_science(it, "mathematica")
}

///|
test "compare/octave" (it : @test.Test) {
  compare_science(it, "octave")
}

///|
test "compare/modelica" (it : @test.Test) {
  compare_science(it, "modelica")
}

///|
test "compare/yacas" (it : @test.Test) {
  compare_science(it, "yacas")
}

///|
test "compare/oz" (it : @test.Test) {
  compare_science(it, "oz")
}

///|
test "compare/smalltalk" (it : @test.Test) {
  compare_science(it, "smalltalk")
}

///|
test "compare/ecl" (it : @test.Test) {
  compare_science(it, "ecl")
}

///|
test "compare/fcl" (it : @test.Test) {
  compare_science(it, "fcl")
}

///|
test "compare/mirc" (it : @test.Test) {
  compare_science(it, "mirc")
}

///|
test "compare/nsis" (it : @test.Test) {
  compare_science(it, "nsis")
}

///|
test "compare/spreadsheet" (it : @test.Test) {
  compare_science(it, "spreadsheet")
}

///|
test "compare/xquery" (it : @test.Test) {
  compare_science(it, "xquery")
}
