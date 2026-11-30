///|
test "short same-line reads slice only the requested code units" {
  let calls = []
  let range = @text.range_text(
    ["a long line"],
    @selection.Pos::new(0, 7),
    @selection.Pos::new(0, 8),
    (s, from, to) => {
      calls.push((from, to))
      s[from:to].to_owned()
    },
  )
  assert_eq(range, ["l"])
  assert_eq(calls, [(7, 8)])
}
