///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("webidl", aliases=["web-idl"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
