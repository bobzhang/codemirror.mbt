///|
/// Placeholder until the native sparql mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("sparql", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
