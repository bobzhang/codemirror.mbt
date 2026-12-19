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
    "d" => @d.mode().tokenizer()
    "pascal" => @pascal.mode().tokenizer()
    "fortran" => @fortran.mode().tokenizer()
    "verilog" => @verilog.mode().tokenizer()
    "systemverilog" => @verilog.mode(systemverilog=true).tokenizer()
    "vhdl" => @vhdl.mode().tokenizer()
    "crystal" => @crystal.mode().tokenizer()
    "groovy" => @groovy.mode().tokenizer()
    "haxe" => @haxe.mode().tokenizer()
    "hxml" => @haxe.hxml_mode().tokenizer()
    "protobuf" => @protobuf.mode().tokenizer()
    "powershell" => @powershell.mode().tokenizer()
    "vb" => @vb.mode().tokenizer()
    "vbscript" => @vbscript.mode().tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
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
