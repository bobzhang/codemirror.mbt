///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "rst",
      aliases: ["restructuredtext"],
      build: resolve => mode(resolve~).tokenizer(),
    },
  ]
}
