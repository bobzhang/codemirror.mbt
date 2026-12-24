///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("typst", aliases=["typ"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
