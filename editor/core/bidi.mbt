// Bidi ordering of lines; the algorithm lives in `@model` (src/util/bidi.js).

///|
pub using @model {type BidiOrder, type BidiSpan}

///|
using @model {
  bidi_ordering,
  iterate_bidi_sections,
  get_bidi_part_at,
  bidi_other,
}

///|
/// Get the bidi ordering for the given line (and cache it).
pub fn get_order(line : Line, direction : String) -> BidiOrder {
  match line.order {
    NotComputed => {
      let o = bidi_ordering(line.text, direction)
      line.order = o
      o
    }
    o => o
  }
}
