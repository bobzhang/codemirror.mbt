///|
test "a nested run_deferred_tasks leaves the new tasks to the running drain" {
  let log = []
  defer_soon(() => {
    log.push("a")
    defer_soon(() => log.push("c"))
    run_deferred_tasks()
    log.push("a done")
  })
  defer_soon(() => log.push("b"))
  run_deferred_tasks()
  debug_inspect(log, content="[\"a\", \"a done\", \"b\", \"c\"]")
  // The drain can run again afterwards.
  defer_soon(() => log.push("d"))
  run_deferred_tasks()
  assert_eq(log.length(), 5)
}
