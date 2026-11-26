///|
fn main {
  if !@js.has_dom() {
    return
  }
  let doc = @js.document()
  guard doc.get_element_by_id("editor") is Some(place) else { return }
  let cm = @core.Editor::create(
    place,
    config={
      "value": "function hello(name) {\n  return \"Hello, \" + name + \"!\";\n}\n\n// Edit me.\n",
      "lineNumbers": true,
      "tabSize": 2,
    },
  )
  @js.global_this().set("editor", @js.JsVal::wrap(cm))
}
