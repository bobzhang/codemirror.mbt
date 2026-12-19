///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("handlebars", aliases=["hbs", "mustache"], build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
