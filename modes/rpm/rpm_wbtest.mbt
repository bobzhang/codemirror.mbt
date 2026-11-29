///|
test "an edited changelog line invalidates the failed email interval once" {
  let scan = EmailScan::new()
  let run = "x".repeat(2048)
  assert_eq(scan.length_at(run + run, 0), 0)
  assert_eq(scan.failed_end, 4096)
  let edited = run + "@d" + " ".repeat(2046)
  assert_eq(scan.length_at(edited, 0), 2050)
  assert_eq(scan.failed_end, 0)
  assert_eq(scan.length_at(edited, 2050), 0)
}
