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
