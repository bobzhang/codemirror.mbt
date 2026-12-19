///|
/// Tokenizers built so far, by canonical name. Each language is built once,
/// so a fence that names it shares its interned states.
let built : Map[String, @syntax.Tokenizer] = Map([])

///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "yaml" | "yml" => Some("yaml")
    "toml" => Some("toml")
    "xml" | "xsl" | "xslt" | "xsd" | "svg" | "rss" | "plist" => Some("xml")
    "html" | "htm" | "xhtml" => Some("html")
    "dockerfile" | "docker" => Some("dockerfile")
    "diff" | "patch" => Some("diff")
    "properties" | "ini" => Some("properties")
    "sql" => Some("sql")
    "mysql" => Some("mysql")
    "mariadb" => Some("mariadb")
    "sqlite" => Some("sqlite")
    "postgres" | "postgresql" | "pgsql" => Some("postgres")
    "mssql" | "tsql" => Some("mssql")
    "plsql" => Some("plsql")
    "hive" => Some("hive")
    "cassandra" | "cql" => Some("cassandra")
    "gql" => Some("gql")
    "greenplum" => Some("greenplum")
    "sparksql" => Some("sparksql")
    "esper" => Some("esper")
    "trino" => Some("trino")
    _ => None
  }
}

///|
/// The tokenizer for a language name or alias, ASCII case-insensitive, or
/// `None` for a language without a native mode yet. Markdown fences resolve
/// their languages here too.
pub fn tokenizer(name : String) -> @syntax.Tokenizer? {
  guard canonical(name) is Some(key) else { return None }
  if built.get(key) is Some(tokenizer) {
    return Some(tokenizer)
  }
  let tokenizer = match key {
    "moonbit" => @moonbit.tokenizer
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    "yaml" => @yaml.tokenizer
    "toml" => @toml.tokenizer
    "xml" => @xml.tokenizer
    "html" => @xml.html_tokenizer
    "dockerfile" => @dockerfile.tokenizer
    "diff" => @diff.tokenizer
    "properties" => @properties.tokenizer
    "sql" => @sql.tokenizer
    "gfm" => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
    // The other SQL dialects, by their names in `@sql.dialects`.
    dialect => {
      let d = @sql.dialects.iter().find_first(d => d.name == dialect).unwrap()
      @sql.mode(dialect=d).tokenizer()
    }
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "yaml", "yml", "toml", "xml", "xsl",
  "xslt", "xsd", "svg", "rss", "plist", "html", "htm", "xhtml", "dockerfile", "docker",
  "diff", "patch", "properties", "ini", "sql", "mysql", "mariadb", "sqlite", "postgres",
  "postgresql", "pgsql", "mssql", "tsql", "plsql", "hive", "cassandra", "cql", "gql",
  "greenplum", "sparksql", "esper", "trino",
]
