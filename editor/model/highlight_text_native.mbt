// Token-type text operations on the native and Wasm-GC backends.

///|
fn next_line_class(ty : String) -> (Int32, Int32, Bool, String)? {
  next_line_class_portable(ty)
}

///|
fn strip_overlay_suffix(ty : String) -> String {
  strip_overlay_suffix_portable(ty)
}
