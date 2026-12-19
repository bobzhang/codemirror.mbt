///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "mscgen", aliases: ["msc"], build: _ => mode().tokenizer(), },
    { name: "xu", aliases: [], build: _ => mode(dialect=Xu).tokenizer(), },
    {
      name: "msgenny",
      aliases: [],
      build: _ => mode(dialect=Msgenny).tokenizer(),
    },
  ]
}
