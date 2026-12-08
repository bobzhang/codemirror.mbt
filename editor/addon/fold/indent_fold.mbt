// Indentation-based folding (the finder is @folding's).

///|
fn init {
  register_finder("indent", portable(@folding.indent_finder))
}
