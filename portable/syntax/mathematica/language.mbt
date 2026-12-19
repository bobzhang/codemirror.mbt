///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("mathematica", aliases=["nb", "wl", "wls"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
