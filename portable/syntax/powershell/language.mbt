///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("powershell", aliases=["ps1", "pwsh"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
