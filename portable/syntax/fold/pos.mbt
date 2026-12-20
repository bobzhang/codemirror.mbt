///|
/// A position in a document: a 0-based line and a UTF-16 offset in it.
#derive(Eq, Compare, Hash, Debug)
pub(all) struct Pos {
  line : Int32
  ch : Int32
}

///|
pub fn Pos::new(line : Int32, ch : Int32) -> Pos {
  { line, ch, }
}
