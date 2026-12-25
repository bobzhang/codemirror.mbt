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
  /// Sections: a heading folds the lines up to the next heading of its
  /// level or a higher one, or to the end of the brackets (`Brackets`) it
  /// is in. A heading starts its line with one or more `marker`s, which the
  /// tokenizer marks as `Heading` and whose number is its level. With
  /// `underlined`, as in Markdown, a line underlined with `=` or `-` is a
  /// heading of level 1 or 2 too, and only lines without indentation count.
  Headings(marker~ : Char, underlined~ : Bool)
  /// The language's own pass over its whole text, for what the rules above
  /// can't describe: MoonBit's declarations (`@moonbit`).
  Outline(Outline)
}

///|
/// A language's own fold pass: `find` reads all of a block of the
/// language's lines and gives its folds, in line numbers from 0 and columns
/// in those lines. The fold pass keeps them, and drops any other range that
/// reaches into an outline fold, from its `header` line (a string's: from
/// the end of its `first` line) to its end, without lying inside the fold
/// or containing it whole. A language has one outline:
/// with more than one `Outline` rule, the last counts.
pub struct Outline {
  /// A name for the pass, unique among outlines: two outlines with the
  /// same name are equal.
  name : String
  find : (ArrayView[StringView]) -> Array[OutlineFold]
}

///|
/// The outline pass `name`, which finds its folds with `find`.
#alias(new, pending_deprecated="Use `Outline(...)` instead")
pub fn Outline::Outline(
  name : String,
  find : (ArrayView[StringView]) -> Array[OutlineFold],
) -> Outline {
  { name, find, }
}

///|
pub impl Eq for Outline with fn equal(self, other) {
  self.name == other.name
}

///|
pub impl Debug for Outline with fn to_repr(self) {
  Repr(self.name)
}

///|
/// A fold an outline found.
#derive(Eq, Debug)
pub(all) enum OutlineFold {
  /// A declaration's body, from `from` to `to` (each a line and a column),
  /// which keeps the declaration's lines from `header` on visible.
  Body(header~ : Int32, from~ : (Int32, Int32), to~ : (Int32, Int32))
  /// A run of line comments, folding after line `first` through `last`.
  Comments(first~ : Int32, last~ : Int32)
  /// A multi-line string, folding after line `first`, which stays visible,
  /// through `last`: `first` is the line the string follows or starts on.
  Strings(first~ : Int32, last~ : Int32)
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
