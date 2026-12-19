///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("ntriples", aliases=["n-triples", "nt"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
