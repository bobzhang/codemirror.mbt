///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "apl" => Some("apl")
    "brainfuck" | "bf" => Some("brainfuck")
    "forth" | "4th" | "fth" => Some("forth")
    "factor" => Some("factor")
    "gas" => Some("gas")
    "z80" => Some("z80")
    "ez80" => Some("ez80")
    "wast" | "wat" => Some("wast")
    "mumps" | "m" => Some("mumps")
    "cobol" | "cbl" | "cob" => Some("cobol")
    "eiffel" | "e" => Some("eiffel")
    "dylan" | "dyl" => Some("dylan")
    "sas" => Some("sas")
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
    "apl" => @apl.mode().tokenizer()
    "brainfuck" => @brainfuck.mode().tokenizer()
    "forth" => @forth.mode().tokenizer()
    "factor" => @factor.mode().tokenizer()
    "gas" => @gas.mode().tokenizer()
    "z80" => @z80.mode().tokenizer()
    "ez80" => @z80.mode(ez80=true).tokenizer()
    "wast" => @wast.mode().tokenizer()
    "mumps" => @mumps.mode().tokenizer()
    "cobol" => @cobol.mode().tokenizer()
    "eiffel" => @eiffel.mode().tokenizer()
    "dylan" => @dylan.mode().tokenizer()
    "sas" => @sas.mode().tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "apl", "brainfuck", "bf", "forth", "4th",
  "fth", "factor", "gas", "z80", "ez80", "wast", "wat", "mumps", "m", "cobol", "cbl",
  "cob", "eiffel", "e", "dylan", "dyl", "sas",
]
