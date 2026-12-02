// The mode package's host values on native and wasm-gc.

///|
/// Whether the text before the cursor makes typing re-indent the line. No
/// pattern can be made on these targets yet (a mode would need a regexp
/// engine), so there is none to match.
pub fn ElectricInput::matches(self : ElectricInput, text : String) -> Bool {
  ignore(self)
  ignore(text)
  abort("ElectricInput has no instances on this target")
}
