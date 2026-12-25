// Conversions between the mode package's host values and JavaScript values.

///|
/// The pattern that, matched against the text before the cursor, makes typing
/// re-indent the line (the mode's `electricInput`). On JavaScript it is a
/// `RegExp`.
#external
pub type ElectricInput

///|
pub fn Foreign::from_jsval(v : @js.JsVal) -> Foreign = "%identity"

///|
pub fn Foreign::to_jsval(self : Foreign) -> @js.JsVal = "%identity"

///|
pub fn ElectricInput::from_regexp(re : @js.RegExp) -> ElectricInput = "%identity"

///|
pub fn ElectricInput::to_regexp(self : ElectricInput) -> @js.RegExp = "%identity"

///|
/// An electric-input pattern from a JavaScript regexp source and flags.
#alias(new, pending_deprecated="Use `ElectricInput(...)` instead")
pub fn ElectricInput::ElectricInput(
  source : String,
  flags~ : String = "",
) -> ElectricInput {
  ElectricInput::from_regexp(@js.RegExp::new(source, flags~))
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
  ignore(matcher)
  ElectricInput::from_regexp(@js.RegExp::new(source, flags~))
}

///|
/// Whether the text before the cursor makes typing re-indent the line: the
/// regexp's own `test`, which advances `lastIndex` for a global or sticky
/// pattern, as upstream's does.
pub extern "js" fn ElectricInput::matches(
  self : ElectricInput,
  text : String,
) -> Bool = "(r, s) => r.test(s)"
