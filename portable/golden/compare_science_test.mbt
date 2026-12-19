// The science, scripting-tool and query languages' native modes against
// CodeMirror's, as in `compare_test.mbt`. Each difference is reviewed in the
// README of the language's package under `portable/syntax`.

///|
fn compare_science(it : @test.Test, language : String) -> Unit raise {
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

///|
/// Run each science mode over every golden sample, of every language, and
/// over every suffix of every line from each state the sample reaches.
/// `TokenSink::push` aborts on tokens out of order; this also checks that
/// every token stays within its line.
test "science modes survive every sample" {
  let languages = [
    "mathematica", "octave", "modelica", "yacas", "oz", "smalltalk", "ecl", "fcl",
    "mirc", "nsis", "spreadsheet", "xquery",
  ]
  for language in languages {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for case in @corpus.all_cases {
      let lines = @syntax.lines(case.1)
      let (_, states) = tokenizer.tokenize_lines(lines[:], Abort)
      let seen : Set[@syntax.TokenizerState] = Set::from_array(states)
      let sink = @syntax.TokenSink::new(Abort)
      for state in seen {
        for line in lines {
          for i in 0..<line.length() {
            let suffix = line[i:]
            ignore(tokenizer.tokenize_line(suffix, state, sink))
            for token in sink.take() {
              assert_true(token.start >= 0 && token.end <= suffix.length())
            }
          }
        }
      }
    }
  }
}
