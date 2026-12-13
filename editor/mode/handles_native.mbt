// The mode package's host values on native and wasm-gc.

///|
/// The pattern that, matched against the text before the cursor, makes typing
/// re-indent the line (the mode's `electricInput`).
pub struct ElectricInput {
  priv matcher : (String) -> Bool
}

///|
/// An electric-input pattern carrying both a JavaScript regexp source/flags
/// and a portable matcher used on native and Wasm-GC. `flags` only configures
/// the JavaScript `RegExp`; `matcher` must implement any flags (such as `i`)
/// itself.
pub fn ElectricInput::of(
  source : String,
  matcher : (String) -> Bool,
  flags~ : String = "",
) -> ElectricInput {
  ignore(source)
  ignore(flags)
  { matcher, }
}

///|
/// Whether the text before the cursor makes typing re-indent the line.
pub fn ElectricInput::matches(self : ElectricInput, text : String) -> Bool {
  (self.matcher)(text)
}
