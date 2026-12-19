///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("diff", aliases=["patch"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
