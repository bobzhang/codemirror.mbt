// CodeMirror 5's code folding (addon/fold), on any editor: the range
// finders and how foldCode picks a range. An editor gives its document,
// tokens and mode through `Source`, and its folds through `Folds`; making
// a fold's mark and widget is the editor's.

///|
using @fold {type Pos}

///|
/// A foldable range: the text from `from` to `to` is what a fold hides.
#derive(Eq, Debug)
pub(all) struct Range {
  from : Pos
  to : Pos
}

///|
/// A token, as upstream's getTokenAt gives it.
#derive(Eq, Debug)
pub(all) struct Token {
  /// Where the token starts and ends on its line.
  start : Int32
  end : Int32
  /// The token's text.
  string : String
  /// Its style (upstream's `type`), `None` for unstyled text.
  style : String?
}

///|
/// What the finders read of the mode at a position (the inner mode, in a
/// mode that nests others).
#derive(Eq, Debug)
pub(all) struct ModeInfo {
  /// The mode's name, under which a fold helper may be registered.
  name : String
  /// Its helper type, which names a fold helper before its name does.
  helper_type : String?
  /// The fold helpers its `fold` property names (one or a list), if it
  /// has one.
  fold : Array[String]?
  /// Its block comment delimiters (`blockCommentStart`, `blockCommentEnd`).
  block_comment : (String, String)?
}

///|
/// What the range finders read of an editor.
pub(open) trait Source {
  /// The first line's number.
  fn first_line(Self) -> Int32
  /// The last line's number.
  fn last_line(Self) -> Int32
  /// The text of a line, `None` outside the document.
  fn line(Self, Int32) -> String?
  /// The tab size (below 1, it counts as 1).
  fn tab_size(Self) -> Int32
  /// The style of the text just before a position, or of the line's first
  /// span at its start (upstream's getTokenTypeAt, which reads the line's
  /// styled spans: neighbouring tokens of one style make one span).
  fn token_style(Self, Pos) -> String?
  /// The token the mode read that starts before a position and ends at or
  /// after it; at a line's start, an empty token (upstream's getTokenAt).
  fn token(Self, Pos) -> Token
  /// The (inner) mode at a position.
  fn mode(Self, Pos) -> ModeInfo
}

///|
/// The folds of an editor, as foldCode reads and clears them.
pub(open) trait Folds {
  /// Whether a fold covers a position.
  fn folded(Self, Pos) -> Bool
  /// Clear the folds covering a position.
  fn unfold(Self, Pos) -> Unit
}

///|
/// Finds the foldable range starting at a position.
pub type Finder = (&Source, Pos) -> Range?

///|
/// A finder trying each of `finders` in turn.
pub fn combine(finders : Array[Finder]) -> Finder {
  (source, start) => {
    for f in finders {
      match f(source, start) {
        Some(r) => return Some(r)
        None => ()
      }
    }
    None
  }
}

///|
fn line_text(source : &Source, n : Int32) -> String {
  source.line(n).unwrap_or("")
}

///|
/// `Pos(line, ch)` clipped to its line (upstream's clipPos, for a line in
/// the document).
fn clip_ch(source : &Source, line : Int32, ch : Int32) -> Pos {
  Pos::new(line, ch.clamp(min=0, max=line_text(source, line).length()))
}
