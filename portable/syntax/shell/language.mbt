///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "shell",
      aliases: ["sh", "bash", "zsh"],
      build: _ => mode().tokenizer(),
    },
  ]
}
