///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new(
      "xml",
      aliases=["xsl", "xslt", "xsd", "svg", "rss", "plist"],
      build=_ => mode().tokenizer(),
    ),
    @syntax.Language::new("html", aliases=["htm", "xhtml"], build=_ => {
      mode(html=true).tokenizer()
    }),
  ]
}
