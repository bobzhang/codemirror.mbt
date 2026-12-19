///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "ttcn",
      aliases: ["ttcn3", "ttcnpp"],
      build: _ => mode().tokenizer(),
    },
  ]
}
