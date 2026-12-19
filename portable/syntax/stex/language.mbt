///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("stex", aliases=["latex", "tex"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
