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
    "c" => @clike.c
    "cpp" => @clike.cpp
    "java" => @clike.java
    "csharp" => @clike.csharp
    "kotlin" => @clike.kotlin
    "scala" => @clike.scala
    "objective-c" => @clike.objective_c
    "objective-c++" => @clike.objective_cpp
    "dart" => @clike.dart
    "glsl" => @clike.glsl
    "nesc" => @clike.nesc
    "squirrel" => @clike.squirrel
    "ceylon" => @clike.ceylon
    "rust" => @rust.tokenizer
    "go" => @go.tokenizer
    "swift" => @swift.tokenizer
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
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
