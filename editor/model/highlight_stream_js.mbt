// Finished streams on JavaScript.

///|
/// On JavaScript a finished stream keeps its link to the parse context: the
/// garbage collector reclaims cycles, and a JavaScript mode that keeps its
/// stream may still call `lookAhead` on it.
fn release_stream(_stream : @mode.StringStream) -> Unit {

}
