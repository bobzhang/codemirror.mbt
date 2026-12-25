///|
pub(all) enum Dialect {
  Sql
  MsSql
  MySql
  MariaDb
  SQLite
  Cassandra
  PlSql
  Hive
  PostgreSql
  Gql
  Greenplum
  SparkSql
  Esper
  Trino
}

///|
fn Dialect::mime(self : Dialect) -> String {
  match self {
    Sql => "text/x-sql"
    MsSql => "text/x-mssql"
    MySql => "text/x-mysql"
    MariaDb => "text/x-mariadb"
    SQLite => "text/x-sqlite"
    Cassandra => "text/x-cassandra"
    PlSql => "text/x-plsql"
    Hive => "text/x-hive"
    PostgreSql => "text/x-pgsql"
    Gql => "text/x-gql"
    Greenplum => "text/x-gpsql"
    SparkSql => "text/x-sparksql"
    Esper => "text/x-esper"
    Trino => "text/x-trino"
  }
}

///|
let configs : Map[String, Conf] = Map([])

///|
fn dialect_config(dialect : Dialect) -> Conf {
  let mime = dialect.mime()
  if configs.get(mime) is Some(conf) {
    return conf
  }
  for entry in sql_mimes {
    let (name, text) = entry
    if name == mime {
      let value = @json.parse(text) catch {
        _ => abort("invalid SQL dialect data")
      }
      guard value is Object(o) else {
        abort("invalid SQL dialect configuration")
      }
      let conf = make_conf(o, 2)
      configs[mime] = conf
      return conf
    }
  }
  abort("missing SQL dialect")
}

///|
/// Start a tokenizer for a built-in SQL dialect.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  dialect~ : Dialect = Sql,
  indent_unit~ : Int32 = 2,
) -> State {
  let conf = dialect_config(dialect)
  {
    conf: if indent_unit == conf.indent_unit {
      conf
    } else {
      { ..conf, indent_unit, }
    },
    tokenize: Base,
    context: None,
  }
}

///|
/// Highlight one query line, retaining nested comments, strings and indentation.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let mut start = 0
  let cursor : Cursor = {
    line,
    start: 0,
    pos: 0,
    line_start: 0,
    foreign_hook: None,
    lowercase: (line, from, to) => {
      // The lexer reads UTF-16 units. A raw token may contain only one half
      // of a scalar, which cannot name a standalone dialect keyword.
      if from < to &&
        (
          line[from].is_trailing_surrogate() ||
          line[to - 1].is_leading_surrogate()
        ) {
        None
      } else {
        Some(@case_mapping.lowercase(line[from:to]))
      }
    },
    indentation: () => source.indentation(),
    column: () => source.column(start),
  }
  @lexer.spans_from_code_units(line, pos => {
    start = pos
    cursor.reset(line, pos, pos)
    let style = self.read(cursor)
    (cursor.pos, style)
  })
}

///|
/// Tokenize a query on JS, Native or Wasm GC.
pub fn tokenize(
  text : String,
  dialect~ : Dialect = Sql,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
