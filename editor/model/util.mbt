// Small helpers for the document code.

///|
fn[T] index_of_phys(arr : Array[T], elt : T) -> Int32 {
  for i, x in arr {
    if physical_equal(x, elt) {
      return i
    }
  }
  -1
}
