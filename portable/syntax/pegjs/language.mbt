///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "pegjs",
      aliases: ["peggy"],
      build: resolve => mode(resolve~).tokenizer(),
    },
  ]
}
