///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("vb", aliases=["vb.net", "vbnet"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
