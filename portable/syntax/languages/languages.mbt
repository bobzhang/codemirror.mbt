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
    "rst" => @rst.mode(resolve=tokenizer).tokenizer()
    "stex" => @stex.mode(resolve=tokenizer).tokenizer()
    "textile" => @textile.mode().tokenizer()
    "troff" => @troff.mode().tokenizer()
    "mbox" => @mbox.mode().tokenizer()
    "asciiarmor" => @asciiarmor.mode().tokenizer()
    "sass" => @sass.mode().tokenizer()
    "stylus" => @stylus.mode().tokenizer()
    "coffeescript" => @coffeescript.mode().tokenizer()
    "livescript" => @livescript.mode().tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "rst", "restructuredtext", "stex", "latex",
  "tex", "textile", "troff", "man", "groff", "mbox", "asciiarmor", "pgp", "sass",
  "stylus", "styl", "coffeescript", "coffee", "coffee-script", "livescript", "ls",
]
