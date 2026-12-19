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
    "python" => @python.tokenizer
    "shell" => @shell.tokenizer
    "lua" => @lua.tokenizer
    "ruby" => @ruby.tokenizer
    "perl" => @perl.tokenizer
    "php" => @php.tokenizer
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "python", "py", "python3", "py3", "shell",
  "sh", "bash", "zsh", "lua", "ruby", "rb", "perl", "pl", "pm", "php",
]
