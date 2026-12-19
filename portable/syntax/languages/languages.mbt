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
    "mathematica" | "nb" | "wl" | "wls" => Some("mathematica")
    "octave" | "matlab" => Some("octave")
    "modelica" | "mo" => Some("modelica")
    "yacas" | "ys" => Some("yacas")
    "oz" => Some("oz")
    "smalltalk" | "st" => Some("smalltalk")
    "ecl" => Some("ecl")
    "fcl" => Some("fcl")
    "mirc" | "mrc" => Some("mirc")
    "nsis" | "nsi" | "nsh" => Some("nsis")
    "spreadsheet" => Some("spreadsheet")
    "xquery" | "xq" | "xqy" => Some("xquery")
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
    "mathematica" => @mathematica.tokenizer
    "octave" => @octave.tokenizer
    "modelica" => @modelica.tokenizer
    "yacas" => @yacas.tokenizer
    "oz" => @oz.tokenizer
    "smalltalk" => @smalltalk.tokenizer
    "ecl" => @ecl.tokenizer
    "fcl" => @fcl.tokenizer
    "mirc" => @mirc.tokenizer
    "nsis" => @nsis.tokenizer
    "spreadsheet" => @spreadsheet.tokenizer
    "xquery" => @xquery.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "mathematica", "nb", "wl", "wls", "octave",
  "matlab", "modelica", "mo", "yacas", "ys", "oz", "smalltalk", "st", "ecl", "fcl",
  "mirc", "mrc", "nsis", "nsi", "nsh", "spreadsheet", "xquery", "xq", "xqy",
]
