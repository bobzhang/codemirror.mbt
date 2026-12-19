///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("erlang", aliases=["erl"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
