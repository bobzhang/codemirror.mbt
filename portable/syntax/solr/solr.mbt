///|
/// Placeholder until the native solr mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("solr", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
