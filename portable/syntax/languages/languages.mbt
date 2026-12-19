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
    "d" => Some("d")
    "pascal" => Some("pascal")
    "fortran" | "f90" | "f95" => Some("fortran")
    "verilog" | "v" => Some("verilog")
    "systemverilog" | "sv" => Some("systemverilog")
    "vhdl" | "vhd" => Some("vhdl")
    "crystal" | "cr" => Some("crystal")
    "groovy" => Some("groovy")
    "haxe" | "hx" => Some("haxe")
    "hxml" => Some("hxml")
    "protobuf" | "proto" => Some("protobuf")
    "powershell" | "ps1" | "pwsh" => Some("powershell")
    "vb" | "vb.net" | "vbnet" => Some("vb")
    "vbscript" | "vbs" => Some("vbscript")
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
    "d" => @d.tokenizer
    "pascal" => @pascal.tokenizer
    "fortran" => @fortran.tokenizer
    "verilog" => @verilog.tokenizer
    "systemverilog" => @verilog.systemverilog_tokenizer
    "vhdl" => @vhdl.tokenizer
    "crystal" => @crystal.tokenizer
    "groovy" => @groovy.tokenizer
    "haxe" => @haxe.tokenizer
    "hxml" => @haxe.hxml_tokenizer
    "protobuf" => @protobuf.tokenizer
    "powershell" => @powershell.tokenizer
    "vb" => @vb.tokenizer
    "vbscript" => @vbscript.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "d", "pascal", "fortran", "f90", "f95",
  "verilog", "v", "systemverilog", "sv", "vhdl", "vhd", "crystal", "cr", "groovy",
  "haxe", "hx", "hxml", "protobuf", "proto", "powershell", "ps1", "pwsh", "vb", "vb.net",
  "vbnet", "vbscript", "vbs",
]
