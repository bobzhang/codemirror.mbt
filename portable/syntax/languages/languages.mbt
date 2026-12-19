///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "python" | "py" | "python3" | "py3" => Some("python")
    "shell" | "sh" | "bash" | "zsh" => Some("shell")
    "lua" => Some("lua")
    "ruby" | "rb" => Some("ruby")
    "perl" | "pl" | "pm" => Some("perl")
    "php" => Some("php")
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
    "css" => Some("css")
    "scss" => Some("scss")
    "less" => Some("less")
    "javascript" | "js" | "mjs" | "cjs" | "ecmascript" | "node" =>
      Some("javascript")
    "typescript" | "ts" | "mts" | "cts" => Some("typescript")
    "json" => Some("json")
    "jsonld" | "json-ld" => Some("jsonld")
    "jsx" => Some("jsx")
    "tsx" => Some("tsx")
    _ => None
  }
}

///|
/// A new tokenizer for a language name or alias, ASCII case-insensitive, or
/// `None` for a language without a native mode yet. Markdown fences and
/// MoonBit's `// language` blocks resolve their languages here too.
///
/// Each call builds a new tokenizer with its own table of interned states,
/// and the languages it embeds are built for it alone. Give each document
/// its own tokenizer and drop it with the document, so the states a
/// document produced do not outlive it.
pub fn tokenizer(name : String) -> @syntax.Tokenizer? {
  guard canonical(name) is Some(key) else { return None }
  let tokenizer = match key {
    "moonbit" => @moonbit.mode(resolve=tokenizer).tokenizer()
    "python" => @python.mode().tokenizer()
    "shell" => @shell.mode().tokenizer()
    "lua" => @lua.mode().tokenizer()
    "ruby" => @ruby.mode().tokenizer()
    "perl" => @perl.mode().tokenizer()
    "php" => @php.mode().tokenizer()
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    "yaml" => @yaml.mode().tokenizer()
    "toml" => @toml.mode().tokenizer()
    "xml" => @xml.mode().tokenizer()
    "html" => @xml.mode(html=true).tokenizer()
    "dockerfile" => @dockerfile.mode().tokenizer()
    "diff" => @diff.mode().tokenizer()
    "properties" => @properties.mode().tokenizer()
    "sql" => @sql.mode().tokenizer()
    "mysql" => @sql.mode(dialect=@sql.mysql).tokenizer()
    "mariadb" => @sql.mode(dialect=@sql.mariadb).tokenizer()
    "sqlite" => @sql.mode(dialect=@sql.sqlite).tokenizer()
    "postgres" => @sql.mode(dialect=@sql.postgres).tokenizer()
    "mssql" => @sql.mode(dialect=@sql.mssql).tokenizer()
    "plsql" => @sql.mode(dialect=@sql.plsql).tokenizer()
    "hive" => @sql.mode(dialect=@sql.hive).tokenizer()
    "cassandra" => @sql.mode(dialect=@sql.cassandra).tokenizer()
    "gql" => @sql.mode(dialect=@sql.gql).tokenizer()
    "greenplum" => @sql.mode(dialect=@sql.greenplum).tokenizer()
    "sparksql" => @sql.mode(dialect=@sql.sparksql).tokenizer()
    "esper" => @sql.mode(dialect=@sql.esper).tokenizer()
    "trino" => @sql.mode(dialect=@sql.trino).tokenizer()
    "css" => @css.mode().tokenizer()
    "scss" => @css.mode(dialect=Scss).tokenizer()
    "less" => @css.mode(dialect=Less).tokenizer()
    "javascript" => @javascript.mode().tokenizer()
    "typescript" => @javascript.mode(dialect=TypeScript).tokenizer()
    "json" => @javascript.mode(dialect=Json).tokenizer()
    "jsonld" => @javascript.mode(dialect=JsonLd).tokenizer()
    "jsx" => @jsx.mode().tokenizer()
    "tsx" => @jsx.mode(typescript=true).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "python", "py", "python3", "py3", "shell",
  "sh", "bash", "zsh", "lua", "ruby", "rb", "perl", "pl", "pm", "php", "yaml", "yml",
  "toml", "xml", "xsl", "xslt", "xsd", "svg", "rss", "plist", "html", "htm", "xhtml",
  "dockerfile", "docker", "diff", "patch", "properties", "ini", "sql", "mysql", "mariadb",
  "sqlite", "postgres", "postgresql", "pgsql", "mssql", "tsql", "plsql", "hive",
  "cassandra", "cql", "gql", "greenplum", "sparksql", "esper", "trino", "css", "scss",
  "less", "javascript", "js", "mjs", "cjs", "ecmascript", "node", "typescript", "ts",
  "mts", "cts", "json", "jsonld", "json-ld", "jsx", "tsx",
]
