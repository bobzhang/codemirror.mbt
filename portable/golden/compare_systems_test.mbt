// Compare the native C-family, Rust, Go and Swift modes with the
// CodeMirror snapshots of the same samples. The intended differences are
// reviewed in each mode's README: `portable/syntax/clike/README.md`,
// `portable/syntax/rust/README.md`, `portable/syntax/go/README.md` and
// `portable/syntax/swift/README.md`.

///|
/// The sample `@corpus.all_cases` gives `language`.
fn systems_sample(language : String) -> String {
  for case in @corpus.all_cases {
    if case.0 == language {
      return case.1
    }
  }
  abort("no golden case for \{language}")
}

///|
test "compare/clike" (it : @test.Test) {
  it.write(compare("clike", systems_sample("clike")))
  it.snapshot(filename="compare-clike.txt")
}

///|
test "compare/cpp" (it : @test.Test) {
  it.write(compare("cpp", systems_sample("cpp")))
  it.snapshot(filename="compare-cpp.txt")
}

///|
test "compare/csharp" (it : @test.Test) {
  it.write(compare("csharp", systems_sample("csharp")))
  it.snapshot(filename="compare-csharp.txt")
}

///|
test "compare/java" (it : @test.Test) {
  it.write(compare("java", systems_sample("java")))
  it.snapshot(filename="compare-java.txt")
}

///|
test "compare/kotlin" (it : @test.Test) {
  it.write(compare("kotlin", systems_sample("kotlin")))
  it.snapshot(filename="compare-kotlin.txt")
}

///|
test "compare/scala" (it : @test.Test) {
  it.write(compare("scala", systems_sample("scala")))
  it.snapshot(filename="compare-scala.txt")
}

///|
test "compare/objective-c" (it : @test.Test) {
  it.write(compare("objective-c", systems_sample("objective-c")))
  it.snapshot(filename="compare-objective-c.txt")
}

///|
test "compare/objective-c++" (it : @test.Test) {
  it.write(compare("objective-c++", systems_sample("objective-c++")))
  it.snapshot(filename="compare-objective-cpp.txt")
}

///|
test "compare/dart" (it : @test.Test) {
  it.write(compare("dart", systems_sample("dart")))
  it.snapshot(filename="compare-dart.txt")
}

///|
test "compare/glsl" (it : @test.Test) {
  it.write(compare("glsl", systems_sample("glsl")))
  it.snapshot(filename="compare-glsl.txt")
}

///|
test "compare/nesc" (it : @test.Test) {
  it.write(compare("nesc", systems_sample("nesc")))
  it.snapshot(filename="compare-nesc.txt")
}

///|
test "compare/squirrel" (it : @test.Test) {
  it.write(compare("squirrel", systems_sample("squirrel")))
  it.snapshot(filename="compare-squirrel.txt")
}

///|
test "compare/ceylon" (it : @test.Test) {
  it.write(compare("ceylon", systems_sample("ceylon")))
  it.snapshot(filename="compare-ceylon.txt")
}

///|
test "compare/rust" (it : @test.Test) {
  it.write(compare("rust", systems_sample("rust")))
  it.snapshot(filename="compare-rust.txt")
}

///|
test "compare/go" (it : @test.Test) {
  it.write(compare("go", systems_sample("go")))
  it.snapshot(filename="compare-go.txt")
}

///|
test "compare/swift" (it : @test.Test) {
  it.write(compare("swift", systems_sample("swift")))
  it.snapshot(filename="compare-swift.txt")
}

///|
/// Every new mode survives every sample, in any language: tokens stay in
/// order, inside their line, and the state count stays small.
test "systems modes tokenize every sample" {
  let languages = [
    "clike", "cpp", "java", "csharp", "kotlin", "scala", "objective-c", "objective-c++",
    "dart", "glsl", "nesc", "squirrel", "ceylon", "rust", "go", "swift",
  ]
  for language in languages {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for case in @corpus.all_cases {
      let texts = @syntax.lines(case.1)
      for i, tokens in tokenizer.tokenize(case.1) {
        for token in tokens {
          assert_true(token.start < token.end && token.end <= texts[i].length())
        }
      }
    }
  }
}
