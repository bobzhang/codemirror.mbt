// View nodes on the native and Wasm-GC backends, where the host defines what
// a node is and the document only stores it.

///|
/// The copy of a shared mark's replacement widget in a linked document. With
/// no DOM, the documents share the host's node.
fn clone_view_node(n : ViewNode) -> ViewNode {
  n
}

///|
/// The node that shows a mark's replacement widget: the content itself, since
/// there is no DOM wrapper to build.
fn make_widget_wrapper(
  content : ViewNode,
  handle_mouse_events : Bool,
  insert_left : Bool,
) -> ViewNode {
  ignore(handle_mouse_events)
  ignore(insert_left)
  content
}
