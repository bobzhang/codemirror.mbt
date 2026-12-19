///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "ntriples",
      aliases: ["n-triples", "nt"],
      build: _ => mode().tokenizer(),
    },
  ]
}
