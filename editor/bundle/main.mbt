///|
/// Installs `window.CodeMirror`: a drop-in replacement for CodeMirror 5's
/// lib/codemirror.js, implemented by the MoonBit port. It also defines the
/// mode `native`, which highlights with the native tokenizers of the
/// demo's languages: `{ name: "native", language: "moonbit" }`.
fn main {
  ignore(@jsapi.install_global())
  @native_mode.define_mode(@languages.registry())
}
