// Compare the native configuration, query and data-format modes with the
// CodeMirror snapshots of the same samples. Each difference is reviewed in
// `portable/syntax/<language>/README.md`.

///|
test "compare/nginx" (it : @test.Test) {
  it.write(compare("nginx", sample_nginx))
  it.snapshot(filename="compare-nginx.txt")
}

///|
test "compare/cmake" (it : @test.Test) {
  it.write(compare("cmake", sample_cmake))
  it.snapshot(filename="compare-cmake.txt")
}

///|
test "compare/http" (it : @test.Test) {
  it.write(compare("http", sample_http))
  it.snapshot(filename="compare-http.txt")
}

///|
test "compare/puppet" (it : @test.Test) {
  it.write(compare("puppet", sample_puppet))
  it.snapshot(filename="compare-puppet.txt")
}

///|
test "compare/rpm" (it : @test.Test) {
  it.write(compare("rpm", sample_rpm))
  it.snapshot(filename="compare-rpm.txt")
}

///|
test "compare/rpm-changes" (it : @test.Test) {
  it.write(compare("rpm-changes", sample_rpm_changes))
  it.snapshot(filename="compare-rpm-changes.txt")
}

///|
test "compare/sieve" (it : @test.Test) {
  it.write(compare("sieve", sample_sieve))
  it.snapshot(filename="compare-sieve.txt")
}

///|
test "compare/asterisk" (it : @test.Test) {
  it.write(compare("asterisk", sample_asterisk))
  it.snapshot(filename="compare-asterisk.txt")
}

///|
test "compare/tcl" (it : @test.Test) {
  it.write(compare("tcl", sample_tcl))
  it.snapshot(filename="compare-tcl.txt")
}

///|
test "compare/gherkin" (it : @test.Test) {
  it.write(compare("gherkin", sample_gherkin))
  it.snapshot(filename="compare-gherkin.txt")
}

///|
test "compare/ntriples" (it : @test.Test) {
  it.write(compare("ntriples", sample_ntriples))
  it.snapshot(filename="compare-ntriples.txt")
}

///|
test "compare/turtle" (it : @test.Test) {
  it.write(compare("turtle", sample_turtle))
  it.snapshot(filename="compare-turtle.txt")
}

///|
test "compare/sparql" (it : @test.Test) {
  it.write(compare("sparql", sample_sparql))
  it.snapshot(filename="compare-sparql.txt")
}

///|
test "compare/cypher" (it : @test.Test) {
  it.write(compare("cypher", sample_cypher))
  it.snapshot(filename="compare-cypher.txt")
}

///|
test "compare/pig" (it : @test.Test) {
  it.write(compare("pig", sample_pig))
  it.snapshot(filename="compare-pig.txt")
}

///|
test "compare/q" (it : @test.Test) {
  it.write(compare("q", sample_q))
  it.snapshot(filename="compare-q.txt")
}

///|
test "compare/solr" (it : @test.Test) {
  it.write(compare("solr", sample_solr))
  it.snapshot(filename="compare-solr.txt")
}
