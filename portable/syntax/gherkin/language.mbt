///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("gherkin", aliases=["feature"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
