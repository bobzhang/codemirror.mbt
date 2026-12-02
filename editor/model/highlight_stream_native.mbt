// Finished streams on the native and Wasm-GC backends.

///|
/// Drop a finished stream's link to the parse context. Modes may keep the
/// last stream in their state (the overlay mode does, to recognize it), and
/// the context holds that state, so on a reference-counting backend the link
/// would make a cycle that outlives the call.
fn release_stream(stream : @mode.StringStream) -> Unit {
  stream.line_oracle = None
}
