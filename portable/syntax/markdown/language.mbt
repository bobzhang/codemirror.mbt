///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "markdown",
      aliases: ["md"],
      build: resolve => mode(resolve~).tokenizer(),
    },
    {
      name: "gfm",
      aliases: [],
      build: resolve => mode(gfm=true, resolve~).tokenizer(),
    },
  ]
}
