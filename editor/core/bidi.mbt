// Bidi ordering of lines; the algorithm lives in `@model` (src/util/bidi.js).

///|
/// Get the bidi ordering for the given line (and cache it).
pub fn get_order(line : Line, direction : String) -> @model.BidiOrder {
  match line.order {
    NotComputed => {
      let o = @model.bidi_ordering(line.text, direction)
      line.order = o
      o
    }
    o => o
  }
}
