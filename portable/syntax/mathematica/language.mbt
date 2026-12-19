///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "mathematica",
      aliases: ["nb", "wl", "wls"],
      build: _ => mode().tokenizer(),
    },
  ]
}
