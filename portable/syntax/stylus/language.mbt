///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("stylus", aliases=["styl"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
