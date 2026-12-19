///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("haskell", aliases=["hs"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
