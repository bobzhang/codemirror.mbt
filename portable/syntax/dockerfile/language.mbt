///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("dockerfile", aliases=["docker"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
