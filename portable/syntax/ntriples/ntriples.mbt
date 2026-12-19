///|
/// Placeholder until the native ntriples mode lands: no tokens.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("ntriples", initial=(), tokenize_line=(_, _, _) => ())
}

///|
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
