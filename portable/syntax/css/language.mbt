///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("css", build=_ => mode().tokenizer()),
    @syntax.Language::new("scss", build=_ => mode(dialect=Scss).tokenizer()),
    @syntax.Language::new("less", build=_ => mode(dialect=Less).tokenizer()),
  ]
}
