///|
/// The native languages the browser demo offers: those of its samples, and
/// those their blocks embed. Listing them, rather than every language,
/// keeps the others out of the bundle.
pub fn registry() -> @syntax.Registry {
  @syntax.Registry::new(
    [
      ..@moonbit.languages(),
      ..@markdown.languages(),
      ..@typst.languages(),
      ..@javascript.languages(),
      ..@jsx.languages(),
      ..@python.languages(),
      ..@rust.languages(),
      ..@go.languages(),
      ..@haskell.languages(),
      ..@mllike.languages(),
      ..@clike.languages(),
      ..@css.languages(),
      ..@xml.languages(),
      ..@sql.languages(),
      ..@yaml.languages(),
      ..@shell.languages(),
      ..@toml.languages(),
      ..@dockerfile.languages(),
      ..@htmlmixed.languages(),
      ..@vue.languages(),
      ..@pug.languages(),
      ..@slim.languages(),
      ..@ruby.languages(),
      ..@yaml_frontmatter.languages(),
    ],
  ) catch {
    clash => abort("\{clash}")
  }
}
