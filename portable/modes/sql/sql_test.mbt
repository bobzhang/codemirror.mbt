///|
fn tokens(s : @sql.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line)
  .filter_map(t => {
    let word = line[t.start:t.end].to_owned()
    if word == " " {
      None
    } else {
      Some((word, t.style))
    }
  })
}

///|
test "built-in dialects and signed, fractional and radix numbers" {
  let dialects : Array[@sql.Dialect] = [
    Sql,
    MsSql,
    MySql,
    MariaDb,
    SQLite,
    Cassandra,
    PlSql,
    Hive,
    PostgreSql,
    Gql,
    Greenplum,
    SparkSql,
    Esper,
    Trino,
  ]
  for dialect in dialects {
    assert_eq(tokens(@sql.State::new(dialect~), "SeLeCt")[0].1, Some("keyword"))
  }
  let s = @sql.State::new(dialect=MySql)
  assert_eq(tokens(s, "0xA 0b10 b'01' x'FF' 123.12E-3 12. .50e2 99.."), [
    ("0xA", Some("number")),
    ("0b10", Some("number")),
    ("b'01'", Some("number")),
    ("x'FF'", Some("number")),
    ("123.12E-3", Some("number")),
    ("12.", Some("number")),
    (".50e2", Some("number")),
    ("99", Some("number")),
    ("..", None),
  ])
  assert_eq(tokens(s, "?; --x -- ok"), [
    ("?;", Some("variable-3")),
    ("--", Some("operator")),
    ("x", None),
    ("-- ok", Some("comment")),
  ])
}

///|
test "MySQL and SQLite built-in hooks and PostgreSQL escaping" {
  let mysql = @sql.State::new(dialect=MySql)
  assert_eq(tokens(mysql, "@@session.name @'a'x'b' \\g \\N"), [
    ("@@session.name", Some("variable-2")),
    ("@'a'x'b'", Some("variable-2")),
    ("\\g", Some("variable-2")),
    ("\\N", Some("atom")),
  ])
  assert_eq(tokens(@sql.State::new(dialect=SQLite), "\"a\" :p $k ?value"), [
    ("\"a\"", Some("variable-2")),
    (":p", Some("variable-2")),
    ("$k", Some("variable-2")),
    ("?value", Some("variable-2")),
  ])
  let pg = @sql.State::new(dialect=PostgreSql)
  assert_eq(tokens(pg, "E'x\\'y' TIMESTAMP '2026'"), [
    ("E", Some("keyword")),
    ("'x\\'y'", Some("string")),
    ("TIMESTAMP '2026'", Some("number")),
  ])
}

///|
test "nested comments retain state, Unicode ranges and aligned indentation" {
  let s = @sql.State::new(indent_unit=3)
  assert_eq(tokens(s, "/* 😀 /*"), [("/* 😀 /*", Some("comment"))])
  assert_eq(tokens(s, "inner */x\u2028*/"), [
    ("inner */", Some("comment")),
    ("x\u2028*/", Some("comment")),
  ])
  assert_eq(tokens(s, "*/SELECT"), [
    ("*/", Some("comment")),
    ("SELECT", Some("keyword")),
  ])
  assert_eq(s.indent(")"), None)
  ignore(s.tokenize_line("\t(", tab_size=4))
  assert_eq(s.indent("a"), Some(7))
  assert_eq(s.indent(")"), Some(4))
  ignore(s.tokenize_line("a)"))
  ignore(s.tokenize_line("\t (a", tab_size=4))
  assert_eq(s.indent("a"), Some(6))
  assert_eq(s.indent(")"), Some(5))
  let astral = @sql.tokenize("😀abc\r\n")[0]
  assert_eq(astral.map(t => (t.start, t.end, t.style)), [
    (0, 2, None),
    (2, 5, None),
  ])
}

///|
test "Trino brackets and vertical bars share an operator token without opening indentation" {
  let s = @sql.State::new(dialect=Trino)
  assert_eq(tokens(s, "[+"), [("[+", Some("operator"))])
  assert_eq(s.indent("z"), None)
  assert_eq(tokens(s, "~a"), [("~a", None)])
}

///|
test "long quoted radix literals and nested-comment delimiters cross scan windows" {
  let s = @sql.State::new(dialect=MySql)
  let hex = "X'" + "aF09".repeat(512) + "'"
  assert_eq(tokens(s, hex), [(hex, Some("number"))])
  for width in [62, 63, 64, 127, 128, 189, 190, 191, 192, 1024] {
    let prefix = "/*" + "x".repeat(width)
    assert_eq(tokens(s, prefix + "/*n*/end*/SELECT"), [
      (prefix + "/*", Some("comment")),
      ("n*/", Some("comment")),
      ("end*/", Some("comment")),
      ("SELECT", Some("keyword")),
    ])
    let stopped = prefix + "\u2029*/"
    assert_eq(tokens(s, stopped), [(stopped, Some("comment"))])
    assert_eq(tokens(s, "*/SELECT"), [
      ("*/", Some("comment")),
      ("SELECT", Some("keyword")),
    ])
  }
}

///|
test "a host SQL hook can replace the token before the dictionary lookup" {
  let editor = @sql.EditorState::new(
    { "keywords": { "select": true } },
    indent_unit=2,
    foreign_words=_ => None,
    foreign_rule=_ => None,
  )
  let result = editor.read_raw(
    "s",
    0,
    0,
    line_start=0,
    column=() => 0,
    indentation=() => 0,
    hook=(_, start, _) => Some({ line: "select", start, pos: 1, style: None, }),
    lowercase=(line, from, to) => line[from:to].to_owned(),
  )
  assert_eq(result, (0, 6, Some("keyword")))
}
