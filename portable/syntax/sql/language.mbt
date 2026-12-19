///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("sql", build=_ => mode().tokenizer()),
    @syntax.Language::new("mysql", build=_ => mode(dialect=mysql).tokenizer()),
    @syntax.Language::new("mariadb", build=_ => {
      mode(dialect=mariadb).tokenizer()
    }),
    @syntax.Language::new("sqlite", build=_ => mode(dialect=sqlite).tokenizer()),
    @syntax.Language::new("postgres", aliases=["postgresql", "pgsql"], build=_ => {
      mode(dialect=postgres).tokenizer()
    }),
    @syntax.Language::new("mssql", aliases=["tsql"], build=_ => {
      mode(dialect=mssql).tokenizer()
    }),
    @syntax.Language::new("plsql", build=_ => mode(dialect=plsql).tokenizer()),
    @syntax.Language::new("hive", build=_ => mode(dialect=hive).tokenizer()),
    @syntax.Language::new("cassandra", aliases=["cql"], build=_ => {
      mode(dialect=cassandra).tokenizer()
    }),
    @syntax.Language::new("gql", build=_ => mode(dialect=gql).tokenizer()),
    @syntax.Language::new("greenplum", build=_ => {
      mode(dialect=greenplum).tokenizer()
    }),
    @syntax.Language::new("sparksql", build=_ => {
      mode(dialect=sparksql).tokenizer()
    }),
    @syntax.Language::new("esper", build=_ => mode(dialect=esper).tokenizer()),
    @syntax.Language::new("trino", build=_ => mode(dialect=trino).tokenizer()),
  ]
}
