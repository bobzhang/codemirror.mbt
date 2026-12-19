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
  "moonbit", "mbt", "markdown", "md", "gfm", "css", "scss", "less", "javascript",
  "js", "mjs", "cjs", "ecmascript", "node", "typescript", "ts", "mts", "cts", "json",
  "jsonld", "json-ld", "jsx", "tsx",
]
