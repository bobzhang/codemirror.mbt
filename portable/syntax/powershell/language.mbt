///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "powershell",
      aliases: ["ps1", "pwsh"],
      build: _ => mode().tokenizer(),
    },
  ]
}
