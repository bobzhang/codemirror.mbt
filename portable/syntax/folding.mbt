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
  /// Runs of two or more lines holding only a line comment that starts with
  /// this prefix. Lines starting with `docs`, doc comments that document
  /// what follows them, never join a run.
  LineComments(String, docs~ : String?)
  /// Regions between marker comments: a line starting (after whitespace)
  /// with `prefix`, then optional spaces, then the word `start` opens one;
  /// such a line with `end` closes the innermost. `Regions(prefix="//",
  /// start="#region", end="#endregion")` reads `// #region Setup`.
  Regions(prefix~ : String, start~ : String, end~ : String)
  /// By indentation: a line folds the lines after it that are blank or
  /// indented deeper, through the last that is not blank.
  Indentation
  /// Markdown sections: a heading folds the lines up to the next heading
  /// of its level or a higher one. The tokenizer marks headings as
  /// `Heading` from the line's start; `#` headings take their level from
  /// the `#`s, and a line underlined with `=` or `-` is level 1 or 2.
  Headings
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
