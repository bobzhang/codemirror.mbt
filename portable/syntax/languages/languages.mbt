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
    "apl" => @apl.tokenizer
    "brainfuck" => @brainfuck.tokenizer
    "forth" => @forth.tokenizer
    "factor" => @factor.tokenizer
    "gas" => @gas.tokenizer
    "z80" => @z80.tokenizer
    "ez80" => @z80.ez80_tokenizer
    "wast" => @wast.tokenizer
    "mumps" => @mumps.tokenizer
    "cobol" => @cobol.tokenizer
    "eiffel" => @eiffel.tokenizer
    "dylan" => @dylan.tokenizer
    "sas" => @sas.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "apl", "brainfuck", "bf", "forth", "4th",
  "fth", "factor", "gas", "z80", "ez80", "wast", "wat", "mumps", "m", "cobol", "cbl",
  "cob", "eiffel", "e", "dylan", "dyl", "sas",
]
