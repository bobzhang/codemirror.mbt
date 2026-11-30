// DOM helpers.

///|
fn class_test(cls : String) -> @js.RegExp {
  @js.RegExp::new("(^|\\s)" + cls + "(?:$|\\s)\\s*")
}

///|
pub fn rm_class(node : @js.Node, cls : String) -> Unit {
  let current = node.class_name()
  match class_test(cls).exec(current) {
    Some(m) => {
      let after = @js.str_slice(
        current,
        m.index + m.text().length(),
        current.length(),
      )
      node.set_class_name(
        @js.str_slice(current, 0, m.index) +
        (if after != "" { m.group(1).unwrap_or("") + after } else { "" }),
      )
    }
    None => ()
  }
}

///|
pub fn add_class(node : @js.Node, cls : String) -> Unit {
  let current = node.class_name()
  if !class_test(cls).matches(current) {
    node.set_class_name(current + (if current != "" { " " } else { "" }) + cls)
  }
}

///|
pub fn join_classes(a : String, b : String) -> String {
  let parts = @js.str_split(a, " ")
  let mut b = b
  for p in parts {
    if p != "" && !class_test(p).matches(b) {
      b = b + " " + p
    }
  }
  b
}

///|
pub fn remove_children(e : @js.Node) -> @js.Node {
  while e.first_child() is Some(c) {
    ignore(e.remove_child(c))
  }
  e
}

///|
pub fn remove_children_and_add(parent : @js.Node, e : @js.Node) -> @js.Node {
  remove_children(parent).append_child(e)
}

///|
/// Create a DOM element.
pub fn elt(
  tag : String,
  children? : Array[@js.Node],
  text? : String,
  class_name? : String,
  style? : String,
) -> @js.Node {
  let e = @js.create_element(@js.document(), tag)
  if class_name is Some(c) && c != "" {
    e.set_class_name(c)
  }
  if style is Some(s) && s != "" {
    e.set_css_text(s)
  }
  if text is Some(t) {
    ignore(e.append_child(@js.create_text_node(@js.document(), t)))
  }
  if children is Some(cs) {
    for c in cs {
      ignore(e.append_child(c))
    }
  }
  e
}

///|
/// Like `elt`, but removes the element from the accessibility tree.
pub fn elt_p(
  tag : String,
  children? : Array[@js.Node],
  text? : String,
  class_name? : String,
  style? : String,
) -> @js.Node {
  let e = elt(tag, children?, text?, class_name?, style?)
  e.set_attribute("role", "presentation")
  e
}

///|
pub fn text_node(t : String) -> @js.Node {
  @js.create_text_node(@js.document(), t)
}

///|
pub fn contains(parent : @js.Node, child : @js.Node) -> Bool {
  parent.contains_node(child)
}

///|
pub fn active_elt(root : @js.Node) -> @js.Node? {
  root.active_element()
}

///|
pub fn select_input(node : @js.Node) -> Unit {
  if ios {
    node.set_selection_start(0)
    node.set_selection_end(node.value().length())
  } else {
    node.select_input()
  }
}

///|
pub fn Editor::owner_doc(self : Editor) -> @js.Node {
  self.display.wrapper.owner_document()
}

///|
pub fn Editor::root(self : Editor) -> @js.Node {
  self.display.wrapper.root_node()
}

///|
pub fn Editor::win(self : Editor) -> @js.Window {
  self.owner_doc().default_view()
}

///|
fn px(v : Double) -> String {
  @js.number_to_string(v) + "px"
}
