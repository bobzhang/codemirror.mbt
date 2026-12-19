///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("moonbit", aliases=["mbt", "mbtx"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
