///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("markdown", aliases=["md"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
    @syntax.Language::new("gfm", build=resolve => {
      mode(gfm=true, resolve~).tokenizer()
    }),
  ]
}
