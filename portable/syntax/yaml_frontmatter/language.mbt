///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("yaml-frontmatter", build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
