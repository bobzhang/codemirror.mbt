// Conversions between the mode package's host values and JavaScript values.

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
pub fn ElectricInput::new(
  source : String,
  flags~ : String = "",
) -> ElectricInput {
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
