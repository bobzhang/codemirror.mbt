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
    "css" => @css.tokenizer
    "scss" => @css.mode(dialect=Scss).tokenizer()
    "less" => @css.mode(dialect=Less).tokenizer()
    "javascript" => @javascript.tokenizer
    "typescript" => @javascript.mode(dialect=TypeScript).tokenizer()
    "json" => @javascript.mode(dialect=Json).tokenizer()
    "jsonld" => @javascript.mode(dialect=JsonLd).tokenizer()
    "jsx" => @jsx.tokenizer
    "tsx" => @jsx.mode(typescript=true).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "css", "scss", "less", "javascript",
  "js", "mjs", "cjs", "ecmascript", "node", "typescript", "ts", "mts", "cts", "json",
  "jsonld", "json-ld", "jsx", "tsx",
]
