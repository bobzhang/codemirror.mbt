///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "rpm",
      aliases: ["rpm-spec", "spec"],
      build: _ => mode().tokenizer(),
    },
    {
      name: "rpm-changes",
      aliases: [],
      build: _ => changes_mode().tokenizer(),
    },
  ]
}
