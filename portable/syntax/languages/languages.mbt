///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "clike" | "c" | "h" => Some("c")
    "cpp" | "c++" | "cc" | "cxx" | "hpp" => Some("cpp")
    "java" => Some("java")
    "csharp" | "c#" | "cs" => Some("csharp")
    "kotlin" | "kt" => Some("kotlin")
    "scala" => Some("scala")
    "objective-c" | "objc" => Some("objective-c")
    "objective-c++" | "objcpp" => Some("objective-c++")
    "dart" => Some("dart")
    "glsl" => Some("glsl")
    "nesc" => Some("nesc")
    "squirrel" => Some("squirrel")
    "ceylon" => Some("ceylon")
    "rust" | "rs" => Some("rust")
    "go" | "golang" => Some("go")
    "swift" => Some("swift")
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
    "c" => @clike.mode(C).tokenizer()
    "cpp" => @clike.mode(Cpp).tokenizer()
    "java" => @clike.mode(Java).tokenizer()
    "csharp" => @clike.mode(CSharp).tokenizer()
    "kotlin" => @clike.mode(Kotlin).tokenizer()
    "scala" => @clike.mode(Scala).tokenizer()
    "objective-c" => @clike.mode(ObjectiveC).tokenizer()
    "objective-c++" => @clike.mode(ObjectiveCpp).tokenizer()
    "dart" => @clike.mode(Dart).tokenizer()
    "glsl" => @clike.mode(Glsl).tokenizer()
    "nesc" => @clike.mode(NesC).tokenizer()
    "squirrel" => @clike.mode(Squirrel).tokenizer()
    "ceylon" => @clike.mode(Ceylon).tokenizer()
    "rust" => @rust.mode().tokenizer()
    "go" => @go.mode().tokenizer()
    "swift" => @swift.mode().tokenizer()
    "gfm" => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
    _ => return None
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "clike", "c", "h", "cpp", "c++", "cc",
  "cxx", "hpp", "java", "csharp", "c#", "cs", "kotlin", "kt", "scala", "objective-c",
  "objc", "objective-c++", "objcpp", "dart", "glsl", "nesc", "squirrel", "ceylon",
  "rust", "rs", "go", "golang", "swift",
]
