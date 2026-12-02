// Small helpers.

///|
fn[T] lst(arr : Array[T]) -> T {
  arr[arr.length() - 1]
}

///|
fn imin(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn imax(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn dmax(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// `s.charAt(i)`: one code unit, or "" outside the string.
fn char_at(s : String, i : Int32) -> String {
  if i >= 0 && i < s.length() {
    s.unsafe_view(start=i, end=i + 1).to_owned()
  } else {
    ""
  }
}

///|
/// `s.charCodeAt(i)`, or -1 outside the string.
fn code_at(s : String, i : Int32) -> Int32 {
  if i >= 0 && i < s.length() {
    s.code_unit_at(i).to_int()
  } else {
    -1
  }
}

///|
/// Returns the value in `[from, to]` closest to `from` that satisfies
/// `pred`. Assumes `to` satisfies `pred`.
pub fn find_first(pred : (Int32) -> Bool, from : Int32, to : Int32) -> Int32 {
  let dir = if from > to { -1 } else { 1 }
  let mut from = from
  let mut to = to
  while true {
    if from == to {
      return from
    }
    // The midpoint, rounded towards `to`'s side as upstream's Math.ceil and
    // Math.floor do (an arithmetic shift floors).
    let sum = from + to
    let mid = if dir < 0 { -(-sum >> 1) } else { sum >> 1 }
    if mid == from {
      return if pred(mid) { from } else { to }
    }
    if pred(mid) {
      to = mid
    } else {
      from = mid + dir
    }
  }
  from
}
