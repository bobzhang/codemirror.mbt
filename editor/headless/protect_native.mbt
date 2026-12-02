// Cleanup after `body` (no foreign exceptions on these targets).

///|
fn try_finally(body : () -> Unit, cleanup : () -> Unit) -> Unit {
  body()
  cleanup()
}
