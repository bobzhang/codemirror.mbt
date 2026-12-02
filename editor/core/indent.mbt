// Indentation.

///|
let non_ws_re : @js.RegExp = @js.RegExp::new("\\S")

///|
/// The editor's indentation options.
fn indent_options(cm : Editor) -> IndentOptions {
  {
    tab_size: cm.options.tab_size,
    indent_unit: cm.options.indent_unit,
    indent_with_tabs: cm.options.indent_with_tabs,
  }
}

///|
/// Indent line `n` of the editor's document (see `@model.indent_line`).
fn indent_line(
  cm : Editor,
  n : Int32,
  how : IndentHow,
  aggressive~ : Bool = false,
) -> Bool {
  @model.indent_line(
    cm.doc,
    n,
    how,
    () => indent_options(cm),
    highlight_config(cm),
    aggressive~,
  )
}
