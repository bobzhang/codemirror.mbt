// The native HTML-family modes (htmlmixed, htmlembedded, vue, haml, pug,
// slim and yaml-frontmatter) against the CodeMirror snapshots of the same
// samples. The differences are reviewed in each mode's README.

///|
test "compare/htmlmixed" (it : @test.Test) {
  it.write(compare("htmlmixed", @corpus.sample_htmlmixed))
  it.snapshot(filename="compare-htmlmixed.txt")
}

///|
test "compare/htmlembedded" (it : @test.Test) {
  it.write(compare("htmlembedded", @corpus.sample_htmlembedded))
  it.snapshot(filename="compare-htmlembedded.txt")
}

///|
test "compare/ejs" (it : @test.Test) {
  it.write(compare("ejs", @corpus.sample_ejs))
  it.snapshot(filename="compare-ejs.txt")
}

///|
test "compare/erb" (it : @test.Test) {
  it.write(compare("erb", @corpus.sample_erb))
  it.snapshot(filename="compare-erb.txt")
}

///|
test "compare/jsp" (it : @test.Test) {
  it.write(compare("jsp", @corpus.sample_htmlembedded))
  it.snapshot(filename="compare-jsp.txt")
}

///|
test "compare/aspx" (it : @test.Test) {
  it.write(compare("aspx", @corpus.sample_htmlembedded))
  it.snapshot(filename="compare-aspx.txt")
}

///|
test "compare/vue" (it : @test.Test) {
  it.write(compare("vue", @corpus.sample_vue))
  it.snapshot(filename="compare-vue.txt")
}

///|
test "compare/yaml-frontmatter" (it : @test.Test) {
  it.write(compare("yaml-frontmatter", @corpus.sample_yaml_frontmatter))
  it.snapshot(filename="compare-yaml-frontmatter.txt")
}

///|
test "compare/haml" (it : @test.Test) {
  it.write(compare("haml", @corpus.sample_haml))
  it.snapshot(filename="compare-haml.txt")
}

///|
test "compare/pug" (it : @test.Test) {
  it.write(compare("pug", @corpus.sample_pug))
  it.snapshot(filename="compare-pug.txt")
}

///|
test "compare/slim" (it : @test.Test) {
  it.write(compare("slim", @corpus.sample_slim))
  it.snapshot(filename="compare-slim.txt")
}
