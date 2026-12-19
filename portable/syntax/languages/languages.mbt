///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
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
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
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
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "nginx", "cmake", "http", "puppet",
  "pp", "rpm", "rpm-spec", "spec", "rpm-changes", "sieve", "siv", "asterisk", "tcl",
  "gherkin", "feature", "ntriples", "n-triples", "nt", "turtle", "ttl", "sparql",
  "rq", "cypher", "cyp", "pig", "q", "solr",
]
