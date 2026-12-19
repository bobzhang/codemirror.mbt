///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("velocity", aliases=["vm", "vtl"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
