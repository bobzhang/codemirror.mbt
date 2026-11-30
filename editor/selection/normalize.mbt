///|
/// Sort and merge ranges in the supplied array. Return the primary range's
/// index in the result. An invalid input index leaves the array untouched.
pub fn normalize_ranges_in_place(
  ranges : Array[Range],
  primary_index~ : Int32,
  allow_touching~ : Bool = false,
) -> Int32? {
  guard primary_index >= 0 && primary_index < ranges.length() else {
    return None
  }
  let prim = ranges[primary_index]
  if ranges.length() == 1 {
    return Some(0)
  }
  ranges.sort_by((a, b) => cmp(a.from(), b.from()))
  // The normalized prefix ends at last. Each unread range is visited once.
  let mut last = 0
  let mut prim_index = if physical_equal(ranges[0], prim) { 0 } else { -1 }
  for i in 1..<ranges.length() {
    let cur = ranges[i]
    let prev = ranges[last]
    let diff = cmp(prev.to(), cur.from())
    if (if allow_touching && !cur.empty() { diff > 0 } else { diff >= 0 }) {
      let from = min_pos(prev.from(), cur.from())
      let to = max_pos(prev.to(), cur.to())
      let inv = if prev.empty() {
        physical_equal(cur.from(), cur.head)
      } else {
        physical_equal(prev.from(), prev.head)
      }
      ranges[last] = Range::new(
        if inv {
          to
        } else {
          from
        },
        if inv {
          from
        } else {
          to
        },
      )
    } else {
      last += 1
      if last != i {
        ranges[last] = cur
      }
    }
    if prim_index < 0 && physical_equal(cur, prim) {
      prim_index = last
    }
  }
  ranges.truncate(last + 1)
  Some(prim_index)
}
