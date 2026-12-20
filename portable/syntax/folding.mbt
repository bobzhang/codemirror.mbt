///|
/// What a language folds, as the whole-document fold pass (`@fold`) reads
/// it. A language lists its rules with `Mode::with_folding`; the tokenizer
/// built from the mode carries them (`Tokenizer::folding`).
#derive(Eq, Debug)
pub(all) enum FoldRule {
  /// Bracket pairs, written as their characters in pairs: `"{}[]"` folds
  /// braces and brackets. Only brackets in punctuation tokens count: not
  /// those in comments, strings, quoted names or interpolation delimiters.
  Brackets(String)
  /// Block comments between these delimiters; `nested` when a comment can
  /// hold another, so a comment ends where its delimiters balance.
  BlockComments(String, String, nested~ : Bool)
}

///|
/// The mode with `rules` as its folding, replacing any it had.
pub fn[S] Mode::with_folding(
  self : Mode[S],
  rules : ReadOnlyArray[FoldRule],
) -> Mode[S] {
  { ..self, folding: rules, }
}

///|
/// The mode's folding rules (`Mode::with_folding`), none by default.
pub fn[S] Mode::folding(self : Mode[S]) -> ReadOnlyArray[FoldRule] {
  self.folding
}

///|
/// The language's folding rules (`Mode::with_folding`), none by default.
pub fn Tokenizer::folding(self : Tokenizer) -> ReadOnlyArray[FoldRule] {
  self.folding
}
