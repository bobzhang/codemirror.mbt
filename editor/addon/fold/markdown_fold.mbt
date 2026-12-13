// Markdown header folding (the finder is @folding's).

///|
fn init {
  register_finder("markdown", portable(@folding.markdown_finder))
}
