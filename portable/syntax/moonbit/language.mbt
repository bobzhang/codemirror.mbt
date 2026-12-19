///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "moonbit",
      aliases: ["mbt"],
      build: resolve => mode(resolve~).tokenizer(),
    },
  ]
}
