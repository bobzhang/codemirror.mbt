///|
/// Installs `window.CodeMirror`: a drop-in replacement for CodeMirror 5's
/// lib/codemirror.js, implemented by the MoonBit port.
fn main {
  ignore(@jsapi.install_global())
}
