///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("jinja2", aliases=["jinja", "j2"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
