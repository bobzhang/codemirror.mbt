// The portable character classes, on native and wasm-gc.

///|
fn word_char_basic(ch : String) -> Bool {
  word_char_basic_portable(ch)
}

///|
fn extending_char(ch : String) -> Bool {
  extending_char_portable(ch)
}

///|
fn space_char(ch : String) -> Bool {
  space_char_portable(ch)
}

///|
fn non_space_index(s : String) -> Int32 {
  non_space_index_portable(s)
}

///|
fn char_at(s : String, i : Int32) -> String {
  char_at_portable(s, i)
}
