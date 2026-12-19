///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("coffeescript", aliases=["coffee", "coffee-script"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
