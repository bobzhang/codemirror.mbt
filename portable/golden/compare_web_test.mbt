// The native web modes (CSS, JavaScript, JSX and their dialects) against
// the CodeMirror snapshots of the same samples. The differences are
// reviewed in each mode's README.

///|
test "compare/css" (it : @test.Test) {
  it.write(compare("css", sample_css))
  it.snapshot(filename="compare-css.txt")
}

///|
test "compare/scss" (it : @test.Test) {
  it.write(compare("scss", sample_scss))
  it.snapshot(filename="compare-scss.txt")
}

///|
test "compare/less" (it : @test.Test) {
  it.write(compare("less", sample_less))
  it.snapshot(filename="compare-less.txt")
}

///|
test "compare/javascript" (it : @test.Test) {
  it.write(compare("javascript", sample_javascript))
  it.snapshot(filename="compare-javascript.txt")
}

///|
test "compare/typescript" (it : @test.Test) {
  it.write(compare("typescript", sample_typescript))
  it.snapshot(filename="compare-typescript.txt")
}

///|
test "compare/json" (it : @test.Test) {
  it.write(compare("json", sample_json))
  it.snapshot(filename="compare-json.txt")
}

///|
test "compare/jsonld" (it : @test.Test) {
  it.write(compare("jsonld", sample_jsonld))
  it.snapshot(filename="compare-jsonld.txt")
}

///|
test "compare/jsx" (it : @test.Test) {
  it.write(compare("jsx", sample_jsx))
  it.snapshot(filename="compare-jsx.txt")
}

///|
test "compare/tsx" (it : @test.Test) {
  it.write(compare("tsx", sample_tsx))
  it.snapshot(filename="compare-tsx.txt")
}
