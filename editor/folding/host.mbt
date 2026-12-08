// Code folding on any editor (port of the editor-independent parts of
// addon/fold: the range finders and how foldCode picks a range). A host
// gives the document, its tokens and its mode; making the fold's mark and
// widget is the host's.

///|
using @selection {type Pos}

///|
/// What the range finders read of an editor.
pub(open) trait FoldHost {
  /// The document.
  fn doc(Self) -> @model.Doc
  /// The style of the token at a position (upstream's getTokenTypeAt).
  fn token_type_at(Self, Pos) -> String?
  /// The token at a position (upstream's getTokenAt).
  fn token_at(Self, Pos) -> @model.Token
  /// The (inner) mode at a position.
  fn mode_at(Self, Pos) -> @mode.Mode
  /// The tab size.
  fn tab_size(Self) -> Int32
  /// Whether a marker is a fold.
  fn is_fold(Self, @model.TextMarker) -> Bool
}

///|
/// A foldable range.
pub(all) struct FoldRange {
  from : Pos
  to : Pos
}

///|
/// Finds the foldable range starting at a position.
pub type RangeFinder = (&FoldHost, Pos) -> FoldRange?

///|
/// A finder trying each of `finders` in turn.
pub fn combine(finders : Array[RangeFinder]) -> RangeFinder {
  (host, start) => {
    for f in finders {
      match f(host, start) {
        Some(r) => return Some(r)
        None => ()
      }
    }
    None
  }
}

///|
fn line_text(host : &FoldHost, n : Int32) -> String {
  host.doc().get_line(n).unwrap_or("")
}
