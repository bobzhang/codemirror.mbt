///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "python" | "py" | "python3" | "py3" => Some("python")
    "shell" | "sh" | "bash" | "zsh" => Some("shell")
    "lua" => Some("lua")
    "ruby" | "rb" => Some("ruby")
    "perl" | "pl" | "pm" => Some("perl")
    "php" => Some("php")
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
    "python" => @python.mode().tokenizer()
    "shell" => @shell.mode().tokenizer()
    "lua" => @lua.mode().tokenizer()
    "ruby" => @ruby.mode().tokenizer()
    "perl" => @perl.mode().tokenizer()
    "php" => @php.mode().tokenizer()
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "python", "py", "python3", "py3", "shell",
  "sh", "bash", "zsh", "lua", "ruby", "rb", "perl", "pl", "pm", "php",
]
