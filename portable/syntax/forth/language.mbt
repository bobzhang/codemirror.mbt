///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("forth", aliases=["4th", "fth"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
