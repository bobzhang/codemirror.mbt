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
    "mathematica" => @mathematica.mode().tokenizer()
    "octave" => @octave.mode().tokenizer()
    "modelica" => @modelica.mode().tokenizer()
    "yacas" => @yacas.mode().tokenizer()
    "oz" => @oz.mode().tokenizer()
    "smalltalk" => @smalltalk.mode().tokenizer()
    "ecl" => @ecl.mode().tokenizer()
    "fcl" => @fcl.mode().tokenizer()
    "mirc" => @mirc.mode().tokenizer()
    "nsis" => @nsis.mode().tokenizer()
    "spreadsheet" => @spreadsheet.mode().tokenizer()
    "xquery" => @xquery.mode().tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "mathematica", "nb", "wl", "wls", "octave",
  "matlab", "modelica", "mo", "yacas", "ys", "oz", "smalltalk", "st", "ecl", "fcl",
  "mirc", "mrc", "nsis", "nsi", "nsh", "spreadsheet", "xquery", "xq", "xqy",
]
