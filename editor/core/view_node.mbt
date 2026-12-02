///|
/// A DOM node stored in document data: gutter markers, line widgets, and the
/// replacement widgets of marks. Document-side code refers to these nodes only
/// through this type, an opaque handle that is a DOM node on JavaScript.
#external
pub type ViewNode

///|
pub fn ViewNode::of_node(node : @js.Node) -> ViewNode = "%identity"

///|
pub fn ViewNode::node(self : ViewNode) -> @js.Node = "%identity"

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
  let wn = @js.create_element(@js.document(), "span")
  wn.set_class_name("CodeMirror-widget")
  ignore(wn.append_child(content.node()))
  wn.set_attribute("role", "presentation")
  if !handle_mouse_events {
    wn.set_attribute("cm-ignore-events", "true")
  }
  if insert_left {
    wn.set_bool_prop("insertLeft", true)
  }
  ViewNode::of_node(wn)
}
