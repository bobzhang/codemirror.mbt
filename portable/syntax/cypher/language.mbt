///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("cypher", aliases=["cyp"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
