///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("puppet", aliases=["pp"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
