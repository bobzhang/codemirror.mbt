///|
/// A DOM node stored in document data: gutter markers, line widgets, and the
/// replacement widgets of marks. Document-side code refers to these nodes only
/// through this type. When that code moves out of `core`, the type becomes
/// `@js.Node` on JavaScript and an opaque handle on other backends. It is
/// private, so `core`'s public signatures still show `@js.Node`.
type ViewNode = @js.Node

///|
/// A deep copy of a view node, for the copy of a shared mark's replacement
/// widget in each linked document.
extern "js" fn clone_view_node(n : ViewNode) -> ViewNode = "(n) => n.cloneNode(true)"

///|
/// The element that shows a mark's replacement widget `content` in the text.
fn make_widget_wrapper(
  content : ViewNode,
  handle_mouse_events : Bool,
  insert_left : Bool,
) -> ViewNode {
  let wn = elt_p("span", children=[content], class_name="CodeMirror-widget")
  if !handle_mouse_events {
    wn.set_attribute("cm-ignore-events", "true")
  }
  if insert_left {
    wn.set_bool_prop("insertLeft", true)
  }
  wn
}
