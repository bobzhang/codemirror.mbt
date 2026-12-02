///|
test "find_first finds the value closest to `from` with a monotone predicate" {
  // Every threshold within small ranges in both directions, including
  // negative and odd sums (the midpoint rounds towards `to`'s side).
  for from in -6..<=6 {
    for to in -6..<=6 {
      let dir = if from > to { -1 } else { 1 }
      // The predicate holds from `k` on (in the direction of travel).
      let steps = (to - from) * dir
      for t in 0..<=steps {
        let k = from + t * dir
        let pred = (x : Int32) => if dir > 0 { x >= k } else { x <= k }
        assert_eq(
          @commands.find_first(pred, from, to),
          k,
          msg="\{from} \{to} \{k}",
        )
      }
    }
  }
}

///|
test "find_first near the ends of the Int32 range" {
  let lo = -1073741823
  let calls = []
  let found = @commands.find_first(
    x => {
      calls.push(x)
      x <= lo - 2
    },
    lo,
    lo - 2,
  )
  debug_inspect(
    (found, calls),
    content=(
      #|(-1073741825, [-1073741824])
    ),
  )
  let hi = 2147483646
  debug_inspect(
    @commands.find_first(x => x >= hi, hi - 2, hi),
    content=(
      #|2147483646
    ),
  )
}
