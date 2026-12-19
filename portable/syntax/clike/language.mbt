///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "c", aliases: ["clike", "h"], build: _ => mode(C).tokenizer(), },
    {
      name: "cpp",
      aliases: ["c++", "cc", "cxx", "hpp"],
      build: _ => mode(Cpp).tokenizer(),
    },
    { name: "java", aliases: [], build: _ => mode(Java).tokenizer(), },
    {
      name: "csharp",
      aliases: ["c#", "cs"],
      build: _ => mode(CSharp).tokenizer(),
    },
    { name: "kotlin", aliases: ["kt"], build: _ => mode(Kotlin).tokenizer(), },
    { name: "scala", aliases: [], build: _ => mode(Scala).tokenizer(), },
    {
      name: "objective-c",
      aliases: ["objc"],
      build: _ => mode(ObjectiveC).tokenizer(),
    },
    {
      name: "objective-c++",
      aliases: ["objcpp"],
      build: _ => mode(ObjectiveCpp).tokenizer(),
    },
    { name: "dart", aliases: [], build: _ => mode(Dart).tokenizer(), },
    { name: "glsl", aliases: [], build: _ => mode(Glsl).tokenizer(), },
    { name: "nesc", aliases: [], build: _ => mode(NesC).tokenizer(), },
    { name: "squirrel", aliases: [], build: _ => mode(Squirrel).tokenizer(), },
    { name: "ceylon", aliases: [], build: _ => mode(Ceylon).tokenizer(), },
  ]
}
