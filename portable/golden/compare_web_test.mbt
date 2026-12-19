// The native web modes (CSS, JavaScript, JSX and their dialects) against
// the CodeMirror snapshots of the same samples. The differences are
// reviewed in each mode's README.

///|
test "compare/css" (it : @test.Test) {
  it.write(compare("css", @corpus.sample_css))
  it.snapshot(filename="compare-css.txt")
}

///|
test "compare/scss" (it : @test.Test) {
  it.write(compare("scss", @corpus.sample_scss))
  it.snapshot(filename="compare-scss.txt")
}

///|
test "compare/less" (it : @test.Test) {
  it.write(compare("less", @corpus.sample_less))
  it.snapshot(filename="compare-less.txt")
}

///|
test "compare/javascript" (it : @test.Test) {
  it.write(compare("javascript", @corpus.sample_javascript))
  it.snapshot(filename="compare-javascript.txt")
}

///|
test "compare/typescript" (it : @test.Test) {
  it.write(compare("typescript", @corpus.sample_typescript))
  it.snapshot(filename="compare-typescript.txt")
}

///|
test "compare/json" (it : @test.Test) {
  // CodeMirror's JSON reads it as JavaScript does; so does the native
  // `jsonc`. The native `json` is strict, compared below.
  it.write(compare("json", @corpus.sample_json, native="jsonc"))
  it.snapshot(filename="compare-json.txt")
}

///|
test "compare/json-strict" (it : @test.Test) {
  it.write(compare("json", @corpus.sample_json))
  it.snapshot(filename="compare-json-strict.txt")
}

///|
test "compare/jsonld" (it : @test.Test) {
  it.write(compare("jsonld", @corpus.sample_jsonld))
  it.snapshot(filename="compare-jsonld.txt")
}

///|
test "compare/jsx" (it : @test.Test) {
  it.write(compare("jsx", @corpus.sample_jsx))
  it.snapshot(filename="compare-jsx.txt")
}

///|
test "compare/tsx" (it : @test.Test) {
  it.write(compare("tsx", @corpus.sample_tsx))
  it.snapshot(filename="compare-tsx.txt")
}
