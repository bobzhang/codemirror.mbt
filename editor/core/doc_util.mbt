// Small portable helpers used by the document code (the rest of misc.mbt
// serves the editor).

///|
fn[T] lst(arr : Array[T]) -> T {
  arr[arr.length() - 1]
}

///|
fn[T] index_of_phys(arr : Array[T], elt : T) -> Int32 {
  for i, x in arr {
    if physical_equal(x, elt) {
      return i
    }
  }
  -1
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
