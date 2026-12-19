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
    "rst" | "restructuredtext" => Some("rst")
    "stex" | "latex" | "tex" => Some("stex")
    "textile" => Some("textile")
    "troff" | "man" | "groff" => Some("troff")
    "mbox" => Some("mbox")
    "asciiarmor" | "pgp" => Some("asciiarmor")
    "sass" => Some("sass")
    "stylus" | "styl" => Some("stylus")
    "coffeescript" | "coffee" | "coffee-script" => Some("coffeescript")
    "livescript" | "ls" => Some("livescript")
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
    "rst" => @rst.mode(resolve=tokenizer).tokenizer()
    "stex" => @stex.mode(resolve=tokenizer).tokenizer()
    "textile" => @textile.tokenizer
    "troff" => @troff.tokenizer
    "mbox" => @mbox.tokenizer
    "asciiarmor" => @asciiarmor.tokenizer
    "sass" => @sass.tokenizer
    "stylus" => @stylus.tokenizer
    "coffeescript" => @coffeescript.tokenizer
    "livescript" => @livescript.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "rst", "restructuredtext", "stex", "latex",
  "tex", "textile", "troff", "man", "groff", "mbox", "asciiarmor", "pgp", "sass",
  "stylus", "styl", "coffeescript", "coffee", "coffee-script", "livescript", "ls",
]
