///|
/// The native languages the browser demo offers: those of its samples, and
/// those their blocks embed. Listing them, rather than every language,
/// keeps the others out of the bundle.
pub fn registry() -> @syntax.Registry {
  @syntax.Registry::new(
    [
      ..@moonbit.languages(),
      ..@markdown.languages(),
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
    ],
  ) catch {
    clash => abort("\{clash}")
  }
}
