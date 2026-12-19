///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("mscgen", aliases=["msc"], build=_ => {
      mode().tokenizer()
    }),
    @syntax.Language::new("xu", build=_ => mode(dialect=Xu).tokenizer()),
    @syntax.Language::new("msgenny", build=_ => {
      mode(dialect=Msgenny).tokenizer()
    }),
  ]
}
