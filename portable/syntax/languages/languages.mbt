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
    "nginx" => @nginx.tokenizer
    "cmake" => @cmake.tokenizer
    "http" => @http.tokenizer
    "puppet" => @puppet.tokenizer
    "rpm" => @rpm.tokenizer
    "rpm-changes" => @rpm.changes_tokenizer
    "sieve" => @sieve.tokenizer
    "asterisk" => @asterisk.tokenizer
    "tcl" => @tcl.tokenizer
    "gherkin" => @gherkin.tokenizer
    "ntriples" => @ntriples.tokenizer
    "turtle" => @turtle.tokenizer
    "sparql" => @sparql.tokenizer
    "cypher" => @cypher.tokenizer
    "pig" => @pig.tokenizer
    "q" => @q.tokenizer
    "solr" => @solr.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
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
