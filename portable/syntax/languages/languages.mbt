///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "d" => Some("d")
    "pascal" => Some("pascal")
    "fortran" | "f90" | "f95" => Some("fortran")
    "verilog" | "v" => Some("verilog")
    "systemverilog" | "sv" => Some("systemverilog")
    "vhdl" | "vhd" => Some("vhdl")
    "crystal" | "cr" => Some("crystal")
    "groovy" => Some("groovy")
    "haxe" | "hx" => Some("haxe")
    "hxml" => Some("hxml")
    "protobuf" | "proto" => Some("protobuf")
    "powershell" | "ps1" | "pwsh" => Some("powershell")
    "vb" | "vb.net" | "vbnet" => Some("vb")
    "vbscript" | "vbs" => Some("vbscript")
    "nginx" => Some("nginx")
    "cmake" => Some("cmake")
    "http" => Some("http")
    "puppet" | "pp" => Some("puppet")
    "rpm" | "rpm-spec" | "spec" => Some("rpm")
    "rpm-changes" => Some("rpm-changes")
    "sieve" | "siv" => Some("sieve")
    "asterisk" => Some("asterisk")
    "tcl" => Some("tcl")
    "gherkin" | "feature" => Some("gherkin")
    "ntriples" | "n-triples" | "nt" => Some("ntriples")
    "turtle" | "ttl" => Some("turtle")
    "sparql" | "rq" => Some("sparql")
    "cypher" | "cyp" => Some("cypher")
    "pig" => Some("pig")
    "q" => Some("q")
    "solr" => Some("solr")
    "clike" | "c" | "h" => Some("c")
    "cpp" | "c++" | "cc" | "cxx" | "hpp" => Some("cpp")
    "java" => Some("java")
    "csharp" | "c#" | "cs" => Some("csharp")
    "kotlin" | "kt" => Some("kotlin")
    "scala" => Some("scala")
    "objective-c" | "objc" => Some("objective-c")
    "objective-c++" | "objcpp" => Some("objective-c++")
    "dart" => Some("dart")
    "glsl" => Some("glsl")
    "nesc" => Some("nesc")
    "squirrel" => Some("squirrel")
    "ceylon" => Some("ceylon")
    "rust" | "rs" => Some("rust")
    "go" | "golang" => Some("go")
    "swift" => Some("swift")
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
    "d" => @d.mode().tokenizer()
    "pascal" => @pascal.mode().tokenizer()
    "fortran" => @fortran.mode().tokenizer()
    "verilog" => @verilog.mode().tokenizer()
    "systemverilog" => @verilog.mode(systemverilog=true).tokenizer()
    "vhdl" => @vhdl.mode().tokenizer()
    "crystal" => @crystal.mode().tokenizer()
    "groovy" => @groovy.mode().tokenizer()
    "haxe" => @haxe.mode().tokenizer()
    "hxml" => @haxe.hxml_mode().tokenizer()
    "protobuf" => @protobuf.mode().tokenizer()
    "powershell" => @powershell.mode().tokenizer()
    "vb" => @vb.mode().tokenizer()
    "vbscript" => @vbscript.mode().tokenizer()
    "nginx" => @nginx.mode().tokenizer()
    "cmake" => @cmake.mode().tokenizer()
    "http" => @http.mode().tokenizer()
    "puppet" => @puppet.mode().tokenizer()
    "rpm" => @rpm.mode().tokenizer()
    "rpm-changes" => @rpm.changes_mode().tokenizer()
    "sieve" => @sieve.mode().tokenizer()
    "asterisk" => @asterisk.mode().tokenizer()
    "tcl" => @tcl.mode().tokenizer()
    "gherkin" => @gherkin.mode().tokenizer()
    "ntriples" => @ntriples.mode().tokenizer()
    "turtle" => @turtle.mode().tokenizer()
    "sparql" => @sparql.mode().tokenizer()
    "cypher" => @cypher.mode().tokenizer()
    "pig" => @pig.mode().tokenizer()
    "q" => @q.mode().tokenizer()
    "solr" => @solr.mode().tokenizer()
    "c" => @clike.mode(C).tokenizer()
    "cpp" => @clike.mode(Cpp).tokenizer()
    "java" => @clike.mode(Java).tokenizer()
    "csharp" => @clike.mode(CSharp).tokenizer()
    "kotlin" => @clike.mode(Kotlin).tokenizer()
    "scala" => @clike.mode(Scala).tokenizer()
    "objective-c" => @clike.mode(ObjectiveC).tokenizer()
    "objective-c++" => @clike.mode(ObjectiveCpp).tokenizer()
    "dart" => @clike.mode(Dart).tokenizer()
    "glsl" => @clike.mode(Glsl).tokenizer()
    "nesc" => @clike.mode(NesC).tokenizer()
    "squirrel" => @clike.mode(Squirrel).tokenizer()
    "ceylon" => @clike.mode(Ceylon).tokenizer()
    "rust" => @rust.mode().tokenizer()
    "go" => @go.mode().tokenizer()
    "swift" => @swift.mode().tokenizer()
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
    "gfm" => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
    _ => return None
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "d", "pascal", "fortran", "f90", "f95",
  "verilog", "v", "systemverilog", "sv", "vhdl", "vhd", "crystal", "cr", "groovy",
  "haxe", "hx", "hxml", "protobuf", "proto", "powershell", "ps1", "pwsh", "vb", "vb.net",
  "vbnet", "vbscript", "vbs", "nginx", "cmake", "http", "puppet", "pp", "rpm", "rpm-spec",
  "spec", "rpm-changes", "sieve", "siv", "asterisk", "tcl", "gherkin", "feature",
  "ntriples", "n-triples", "nt", "turtle", "ttl", "sparql", "rq", "cypher", "cyp",
  "pig", "q", "solr", "clike", "c", "h", "cpp", "c++", "cc", "cxx", "hpp", "java",
  "csharp", "c#", "cs", "kotlin", "kt", "scala", "objective-c", "objc", "objective-c++",
  "objcpp", "dart", "glsl", "nesc", "squirrel", "ceylon", "rust", "rs", "go", "golang",
  "swift", "python", "py", "python3", "py3", "shell", "sh", "bash", "zsh", "lua",
  "ruby", "rb", "perl", "pl", "pm", "php", "yaml", "yml", "toml", "xml", "xsl", "xslt",
  "xsd", "svg", "rss", "plist", "html", "htm", "xhtml", "dockerfile", "docker", "diff",
  "patch", "properties", "ini", "sql", "mysql", "mariadb", "sqlite", "postgres",
  "postgresql", "pgsql", "mssql", "tsql", "plsql", "hive", "cassandra", "cql", "gql",
  "greenplum", "sparksql", "esper", "trino", "css", "scss", "less", "javascript",
  "js", "mjs", "cjs", "ecmascript", "node", "typescript", "ts", "mts", "cts", "json",
  "jsonld", "json-ld", "jsx", "tsx",
]
