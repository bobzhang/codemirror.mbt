// Compare the native data-language modes (YAML, TOML, XML and HTML, SQL and
// its dialects, Dockerfile, diff, properties) with the CodeMirror snapshots
// of the same samples. Each difference is reviewed in the mode's README.

///|
test "compare/yaml" (it : @test.Test) {
  it.write(compare("yaml", @corpus.sample_yaml))
  it.snapshot(filename="compare-yaml.txt")
}

///|
test "compare/toml" (it : @test.Test) {
  it.write(compare("toml", @corpus.sample_toml))
  it.snapshot(filename="compare-toml.txt")
}

///|
test "compare/xml" (it : @test.Test) {
  it.write(compare("xml", @corpus.sample_xml))
  it.snapshot(filename="compare-xml.txt")
}

///|
/// CodeMirror's `html` is `htmlmixed`, which embeds JavaScript and CSS; the
/// native HTML mode does not embed them yet.
test "compare/html" (it : @test.Test) {
  it.write(compare("html", @corpus.sample_htmlmixed))
  it.snapshot(filename="compare-html.txt")
}

///|
test "compare/dockerfile" (it : @test.Test) {
  it.write(compare("dockerfile", @corpus.sample_dockerfile))
  it.snapshot(filename="compare-dockerfile.txt")
}

///|
test "compare/diff" (it : @test.Test) {
  it.write(compare("diff", @corpus.sample_diff))
  it.snapshot(filename="compare-diff.txt")
}

///|
test "compare/properties" (it : @test.Test) {
  it.write(compare("properties", @corpus.sample_properties))
  it.snapshot(filename="compare-properties.txt")
}

///|
/// Every SQL dialect on the shared SQL sample, in one file.
test "compare/sql" (it : @test.Test) {
  for
    dialect in [
      "sql", "mysql", "mariadb", "sqlite", "postgres", "mssql", "plsql", "hive",
      "cassandra", "gql", "greenplum", "sparksql", "esper", "trino",
    ] {
    it.write(compare(dialect, @corpus.sample_sql))
    it.write("\n")
  }
  it.snapshot(filename="compare-sql.txt")
}

///|
/// The data-language modes never abort, whatever text they meet: each runs
/// over every golden sample, and a line's tokens stay within the line.
test "data modes survive every sample" {
  let languages = [
    "yaml", "toml", "xml", "html", "dockerfile", "diff", "properties", "sql", "mysql",
    "postgres", "mssql", "sqlite",
  ]
  for language in languages {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for case in @corpus.all_cases {
      let (_, source) = case
      let lines = @syntax.lines(source)
      for i, tokens in tokenizer.tokenize(source) {
        for token in tokens {
          assert_true(token.start >= 0 && token.end <= lines[i].length())
        }
      }
    }
  }
}
