///|
// The sets were enumerated from each registered CodeMirror 5 MIME type.
test "all 128 ASCII code units agree with the 14 built-in dialects' character classes" {
  let rules : Array[(Dialect, String, String, String)] = [
    (Sql, "!%&*+-/<=>^|~", "()[]{}", ",.:;"),
    (MsSql, "!%&*+-/<=>^|", "(){}", ",./:;"),
    (MySql, "!%&*+-<=>^|", "()[]{}", ",.:;"),
    (MariaDb, "!%&*+-<=>^|", "()[]{}", ",.:;"),
    (SQLite, "!%&*+-/<=>|~", "()[]{}", ",.:;"),
    (Cassandra, "<=>", "()[]{}", ",.:;"),
    (PlSql, "!%*+-/<=>~", "()[]{}", ",.:;"),
    (Hive, "!%*+-<=>", "()[]{}", ",.:;"),
    (PostgreSql, "!#%&*+-/<=>?@^|~", "()[]{}", ",.:;"),
    (Gql, "!%*+-<=>", "()[]{}", ",.:;"),
    (Greenplum, "!#%&*+-/<=>?@^|~", "()[]{}", ",.:;"),
    (SparkSql, "!%&*+-/<=>^|~", "()[]{}", ",.:;"),
    (Esper, "!#%&*+-/<=>?@^|~", "()[]{}", ",.:;"),
    (Trino, "!%*+-/<=>[]|", "()[]{}", ",.:;"),
  ]
  for r in rules {
    let (dialect, operators, brackets, punctuation) = r
    let conf = dialect_config(dialect)
    for code in 0..<128 {
      let unit = code.to_uint16()
      let text = code.to_char().unwrap().to_string()
      assert_eq(
        (conf.operator_chars)(text, 0),
        operators.contains_code_unit(unit),
      )
      assert_eq((conf.brackets)(text, 0), brackets.contains_code_unit(unit))
      assert_eq(
        (conf.punctuation)(text, 0),
        punctuation.contains_code_unit(unit),
      )
    }
  }
}
