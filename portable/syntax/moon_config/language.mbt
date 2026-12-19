///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new(
      "moon_config",
      aliases=["moon.mod", "moon.pkg", "moon.work"],
      build=_ => mode().tokenizer(),
    ),
  ]
}
