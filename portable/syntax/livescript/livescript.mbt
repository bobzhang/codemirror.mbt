///|
/// LiveScript as a `Mode`: the CoffeeScript lexer in its LiveScript
/// dialect, which adds dashed names, `/* */` comments, `\word` and
/// `<[ word list ]>` strings, radix numbers, `//` heregexes, the `!` call
/// and LiveScript's keywords.
pub fn mode() -> @syntax.Mode[@coffeescript.State] {
  @coffeescript.mode(dialect=LiveScript)
}

///|
/// The LiveScript mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()
