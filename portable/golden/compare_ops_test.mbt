// Compare the native configuration, query and data-format modes with the
// CodeMirror snapshots of the same samples. Each difference is reviewed in
// `portable/syntax/<language>/README.md`.

///|
test "compare/nginx" (it : @test.Test) {
  it.write(compare("nginx", @corpus.sample_nginx))
  it.snapshot(filename="compare-nginx.txt")
}

///|
test "compare/cmake" (it : @test.Test) {
  it.write(compare("cmake", @corpus.sample_cmake))
  it.snapshot(filename="compare-cmake.txt")
}

///|
test "compare/http" (it : @test.Test) {
  it.write(compare("http", @corpus.sample_http))
  it.snapshot(filename="compare-http.txt")
}

///|
test "compare/puppet" (it : @test.Test) {
  it.write(compare("puppet", @corpus.sample_puppet))
  it.snapshot(filename="compare-puppet.txt")
}

///|
test "compare/rpm" (it : @test.Test) {
  it.write(compare("rpm", @corpus.sample_rpm))
  it.snapshot(filename="compare-rpm.txt")
}

///|
test "compare/rpm-changes" (it : @test.Test) {
  it.write(compare("rpm-changes", @corpus.sample_rpm_changes))
  it.snapshot(filename="compare-rpm-changes.txt")
}

///|
test "compare/sieve" (it : @test.Test) {
  it.write(compare("sieve", @corpus.sample_sieve))
  it.snapshot(filename="compare-sieve.txt")
}

///|
test "compare/asterisk" (it : @test.Test) {
  it.write(compare("asterisk", @corpus.sample_asterisk))
  it.snapshot(filename="compare-asterisk.txt")
}

///|
test "compare/tcl" (it : @test.Test) {
  it.write(compare("tcl", @corpus.sample_tcl))
  it.snapshot(filename="compare-tcl.txt")
}

///|
test "compare/gherkin" (it : @test.Test) {
  it.write(compare("gherkin", @corpus.sample_gherkin))
  it.snapshot(filename="compare-gherkin.txt")
}

///|
test "compare/ntriples" (it : @test.Test) {
  it.write(compare("ntriples", @corpus.sample_ntriples))
  it.snapshot(filename="compare-ntriples.txt")
}

///|
test "compare/turtle" (it : @test.Test) {
  it.write(compare("turtle", @corpus.sample_turtle))
  it.snapshot(filename="compare-turtle.txt")
}

///|
test "compare/sparql" (it : @test.Test) {
  it.write(compare("sparql", @corpus.sample_sparql))
  it.snapshot(filename="compare-sparql.txt")
}

///|
test "compare/cypher" (it : @test.Test) {
  it.write(compare("cypher", @corpus.sample_cypher))
  it.snapshot(filename="compare-cypher.txt")
}

///|
test "compare/pig" (it : @test.Test) {
  it.write(compare("pig", @corpus.sample_pig))
  it.snapshot(filename="compare-pig.txt")
}

///|
test "compare/q" (it : @test.Test) {
  it.write(compare("q", @corpus.sample_q))
  it.snapshot(filename="compare-q.txt")
}

///|
test "compare/solr" (it : @test.Test) {
  it.write(compare("solr", @corpus.sample_solr))
  it.snapshot(filename="compare-solr.txt")
}
