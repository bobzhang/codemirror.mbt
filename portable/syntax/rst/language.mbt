///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("rst", aliases=["restructuredtext"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
