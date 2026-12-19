// Compare the native markup, stylesheet and CoffeeScript-family modes with
// the CodeMirror snapshots of the same samples, using `compare` from
// `compare_test.mbt`. Each difference group is reviewed in the language's
// `portable/syntax/<language>/README.md`.

///|
/// The golden sample of `language` in `@corpus.all_cases`.
fn markup_sample(language : String) -> String {
  for case in @corpus.all_cases {
    let (name, source) = case
    if name == language {
      return source
    }
  }
  abort("no golden case for \{language}")
}

///|
test "compare/rst" (it : @test.Test) {
  it.write(compare("rst", markup_sample("rst")))
  it.snapshot(filename="compare-rst.txt")
}

///|
test "compare/stex" (it : @test.Test) {
  it.write(compare("stex", markup_sample("stex")))
  it.snapshot(filename="compare-stex.txt")
}

///|
test "compare/textile" (it : @test.Test) {
  it.write(compare("textile", markup_sample("textile")))
  it.snapshot(filename="compare-textile.txt")
}

///|
test "compare/troff" (it : @test.Test) {
  it.write(compare("troff", markup_sample("troff")))
  it.snapshot(filename="compare-troff.txt")
}

///|
test "compare/mbox" (it : @test.Test) {
  it.write(compare("mbox", markup_sample("mbox")))
  it.snapshot(filename="compare-mbox.txt")
}

///|
test "compare/asciiarmor" (it : @test.Test) {
  it.write(compare("asciiarmor", markup_sample("asciiarmor")))
  it.snapshot(filename="compare-asciiarmor.txt")
}

///|
test "compare/sass" (it : @test.Test) {
  it.write(compare("sass", markup_sample("sass")))
  it.snapshot(filename="compare-sass.txt")
}

///|
test "compare/stylus" (it : @test.Test) {
  it.write(compare("stylus", markup_sample("stylus")))
  it.snapshot(filename="compare-stylus.txt")
}

///|
test "compare/coffeescript" (it : @test.Test) {
  it.write(compare("coffeescript", markup_sample("coffeescript")))
  it.snapshot(filename="compare-coffeescript.txt")
}

///|
test "compare/livescript" (it : @test.Test) {
  it.write(compare("livescript", markup_sample("livescript")))
  it.snapshot(filename="compare-livescript.txt")
}
