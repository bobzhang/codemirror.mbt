///|
fn tokens(s : @pig.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Pig keywords, function and type precedence, and punctuation swallowed by keyword variables" {
  let s = @pig.State::new()
  assert_eq(tokens(s, "LOAD group.$0 COUNT(int)"), [
    ("LOAD", Some("keyword")),
    (" ", None),
    ("group.", Some("variable")),
    ("$0", Some("variable")),
    (" ", None),
    ("COUNT", Some("variable-2")),
    ("(", None),
    ("int", Some("variable-3")),
    (")", None),
  ])
  let configured = @pig.State::new(
    keywords=["SSX", "GROUP"],
    builtins=["GROUP)"],
    types=[],
  )
  assert_eq(tokens(configured, "ßx group)"), [
    ("ßx", Some("keyword")),
    (" ", None),
    ("group)", Some("variable-2")),
  ])
}

///|
test "comments and configurable strings preserve the upstream error style" {
  let s = @pig.State::new(multi_line_strings=true)
  assert_eq(tokens(s, "/*𠮷"), [("/*𠮷", Some("comment"))])
  assert_eq(tokens(s, "  */'x"), [
    ("  ", None),
    ("*/", Some("comment")),
    ("'x", Some("error")),
  ])
  assert_eq(tokens(s, "😀'--ok"), [
    ("😀'", Some("error")),
    ("--ok", Some("comment")),
  ])
  let single = @pig.State::new()
  ignore(single.tokenize_line("'x"))
  assert_eq(tokens(single, "LOAD"), [("LOAD", Some("keyword"))])
}

///|
test "custom dictionaries use the same Unicode 18 uppercase mapping on every backend" {
  let s = @pig.State::new(keywords=["꟝"])
  assert_eq(tokens(s, "ɷ"), [("ɷ", Some("keyword"))])
}
