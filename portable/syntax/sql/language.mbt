///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "sql", aliases: [], build: _ => mode().tokenizer(), },
    { name: "mysql", aliases: [], build: _ => mode(dialect=mysql).tokenizer(), },
    {
      name: "mariadb",
      aliases: [],
      build: _ => mode(dialect=mariadb).tokenizer(),
    },
    {
      name: "sqlite",
      aliases: [],
      build: _ => mode(dialect=sqlite).tokenizer(),
    },
    {
      name: "postgres",
      aliases: ["postgresql", "pgsql"],
      build: _ => mode(dialect=postgres).tokenizer(),
    },
    {
      name: "mssql",
      aliases: ["tsql"],
      build: _ => mode(dialect=mssql).tokenizer(),
    },
    { name: "plsql", aliases: [], build: _ => mode(dialect=plsql).tokenizer(), },
    { name: "hive", aliases: [], build: _ => mode(dialect=hive).tokenizer(), },
    {
      name: "cassandra",
      aliases: ["cql"],
      build: _ => mode(dialect=cassandra).tokenizer(),
    },
    { name: "gql", aliases: [], build: _ => mode(dialect=gql).tokenizer(), },
    {
      name: "greenplum",
      aliases: [],
      build: _ => mode(dialect=greenplum).tokenizer(),
    },
    {
      name: "sparksql",
      aliases: [],
      build: _ => mode(dialect=sparksql).tokenizer(),
    },
    { name: "esper", aliases: [], build: _ => mode(dialect=esper).tokenizer(), },
    { name: "trino", aliases: [], build: _ => mode(dialect=trino).tokenizer(), },
  ]
}
