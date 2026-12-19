///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("wast", aliases=["wat"], build=_ => mode().tokenizer()),
  ]
}
