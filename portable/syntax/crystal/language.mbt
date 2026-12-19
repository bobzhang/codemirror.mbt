///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("crystal", aliases=["cr"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
