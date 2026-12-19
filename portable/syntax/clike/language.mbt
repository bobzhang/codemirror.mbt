///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("c", aliases=["clike", "h"], build=_ => {
      mode(C).tokenizer()
    }),
    @syntax.Language::new("cpp", aliases=["c++", "cc", "cxx", "hpp"], build=_ => {
      mode(Cpp).tokenizer()
    }),
    @syntax.Language::new("java", build=_ => mode(Java).tokenizer()),
    @syntax.Language::new("csharp", aliases=["c#", "cs"], build=_ => {
      mode(CSharp).tokenizer()
    }),
    @syntax.Language::new("kotlin", aliases=["kt"], build=_ => {
      mode(Kotlin).tokenizer()
    }),
    @syntax.Language::new("scala", build=_ => mode(Scala).tokenizer()),
    @syntax.Language::new("objective-c", aliases=["objc"], build=_ => {
      mode(ObjectiveC).tokenizer()
    }),
    @syntax.Language::new("objective-c++", aliases=["objcpp"], build=_ => {
      mode(ObjectiveCpp).tokenizer()
    }),
    @syntax.Language::new("dart", build=_ => mode(Dart).tokenizer()),
    @syntax.Language::new("glsl", build=_ => mode(Glsl).tokenizer()),
    @syntax.Language::new("nesc", build=_ => mode(NesC).tokenizer()),
    @syntax.Language::new("squirrel", build=_ => mode(Squirrel).tokenizer()),
    @syntax.Language::new("ceylon", build=_ => mode(Ceylon).tokenizer()),
  ]
}
