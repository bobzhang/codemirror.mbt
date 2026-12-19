///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("pug", aliases=["jade"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
