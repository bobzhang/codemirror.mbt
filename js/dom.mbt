// Minimal DOM bindings used by the editor. All DOM nodes (elements, text
// nodes, documents, fragments, shadow roots) share the `Node` type.

///|
#external
pub type Node

///|
#external
pub type Event

///|
#external
pub type Rect

///|
#external
pub type DomRange

///|
#external
pub type Window

///|
#external
pub type DomSelection

///|
pub fn Node::to_jsval(self : Node) -> JsVal = "%identity"

///|
pub fn Node::from_jsval(v : JsVal) -> Node = "%identity"

///|
pub fn Event::to_jsval(self : Event) -> JsVal = "%identity"

///|
pub fn Event::from_jsval(v : JsVal) -> Event = "%identity"

///|
pub fn Window::to_jsval(self : Window) -> JsVal = "%identity"

///|
pub fn Rect::to_jsval(self : Rect) -> JsVal = "%identity"

///|
pub fn Rect::from_jsval(v : JsVal) -> Rect = "%identity"

///|
fn opt_node(v : JsVal) -> Node? {
  if v.is_nullish() {
    None
  } else {
    Some(Node::from_jsval(v))
  }
}

///|
pub extern "js" fn Node::equal(self : Node, other : Node) -> Bool = "(a, b) => a === b"

///|
pub impl Eq for Node with fn equal(a, b) {
  a.equal(b)
}

// ---- Document / window -----------------------------------------------------

///|
pub extern "js" fn document() -> Node = "() => document"

///|
pub extern "js" fn window() -> Window = "() => window"

///|
pub extern "js" fn create_element(doc : Node, tag : String) -> Node = "(d, t) => (d.ownerDocument || d).createElement(t)"

///|
pub extern "js" fn create_text_node(doc : Node, text : String) -> Node = "(d, t) => (d.ownerDocument || d).createTextNode(t)"

///|
pub extern "js" fn create_fragment(doc : Node) -> Node = "(d) => (d.ownerDocument || d).createDocumentFragment()"

///|
extern "js" fn body_raw(doc : Node) -> JsVal = "(d) => d.body"

///|
pub fn Node::body(self : Node) -> Node? {
  opt_node(body_raw(self))
}

///|
extern "js" fn document_element_raw(doc : Node) -> JsVal = "(d) => d.documentElement"

///|
pub fn Node::document_element(self : Node) -> Node? {
  opt_node(document_element_raw(self))
}

///|
extern "js" fn get_element_by_id_raw(doc : Node, id : String) -> JsVal = "(d, id) => d.getElementById(id)"

///|
pub fn Node::get_element_by_id(self : Node, id : String) -> Node? {
  opt_node(get_element_by_id_raw(self, id))
}

///|
extern "js" fn query_selector_raw(n : Node, sel : String) -> JsVal = "(n, s) => n.querySelector ? n.querySelector(s) : null"

///|
pub fn Node::query_selector(self : Node, sel : String) -> Node? {
  opt_node(query_selector_raw(self, sel))
}

///|
extern "js" fn owner_document_raw(n : Node) -> JsVal = "(n) => n.ownerDocument"

///|
/// The owning document, or the node itself when it is a document.
pub fn Node::owner_document(self : Node) -> Node {
  match opt_node(owner_document_raw(self)) {
    Some(d) => d
    None => self
  }
}

///|
pub extern "js" fn Node::default_view(self : Node) -> Window = "(d) => d.defaultView || window"

///|
pub extern "js" fn Window::document(self : Window) -> Node = "(w) => w.document"

///|
pub extern "js" fn Window::inner_height(self : Window) -> Double = "(w) => w.innerHeight"

///|
pub extern "js" fn Window::inner_width(self : Window) -> Double = "(w) => w.innerWidth"

///|
pub extern "js" fn Window::page_x_offset(self : Window) -> Double = "(w) => w.pageXOffset || (w.document.documentElement || w.document.body).scrollLeft"

///|
pub extern "js" fn Window::page_y_offset(self : Window) -> Double = "(w) => w.pageYOffset || (w.document.documentElement || w.document.body).scrollTop"

///|
pub extern "js" fn Window::get_selection(self : Window) -> DomSelection = "(w) => w.getSelection()"

///|
pub extern "js" fn Window::focus(self : Window) -> Unit = "(w) => w.focus()"

///|
pub extern "js" fn Window::scroll_to(
  self : Window,
  x : Double,
  y : Double,
) -> Unit = "(w, x, y) => w.scrollTo(x, y)"

///|
extern "js" fn frame_element_raw(w : Window) -> JsVal = "(w) => { try { return w.frameElement } catch (e) { return null } }"

///|
pub fn Window::frame_element(self : Window) -> Node? {
  opt_node(frame_element_raw(self))
}

///|
pub extern "js" fn Window::add_event_listener(
  self : Window,
  ty : String,
  f : (Event) -> Unit,
) -> Unit = "(w, t, f) => w.addEventListener(t, f, false)"

///|
pub extern "js" fn Window::remove_event_listener(
  self : Window,
  ty : String,
  f : (Event) -> Unit,
) -> Unit = "(w, t, f) => w.removeEventListener(t, f, false)"

///|
pub extern "js" fn Window::get_computed_style(
  self : Window,
  n : Node,
  prop : String,
) -> String = "(w, n, p) => (w.getComputedStyle ? w.getComputedStyle(n) : n.currentStyle)[p] || ''"

///|
pub extern "js" fn Window::device_pixel_ratio(self : Window) -> Double = "(w) => w.devicePixelRatio || 1"

// ---- Tree navigation --------------------------------------------------------

///|
extern "js" fn parent_node_raw(n : Node) -> JsVal = "(n) => n.parentNode"

///|
pub fn Node::parent_node(self : Node) -> Node? {
  opt_node(parent_node_raw(self))
}

///|
extern "js" fn first_child_raw(n : Node) -> JsVal = "(n) => n.firstChild"

///|
pub fn Node::first_child(self : Node) -> Node? {
  opt_node(first_child_raw(self))
}

///|
extern "js" fn last_child_raw(n : Node) -> JsVal = "(n) => n.lastChild"

///|
pub fn Node::last_child(self : Node) -> Node? {
  opt_node(last_child_raw(self))
}

///|
extern "js" fn next_sibling_raw(n : Node) -> JsVal = "(n) => n.nextSibling"

///|
pub fn Node::next_sibling(self : Node) -> Node? {
  opt_node(next_sibling_raw(self))
}

///|
extern "js" fn previous_sibling_raw(n : Node) -> JsVal = "(n) => n.previousSibling"

///|
pub fn Node::previous_sibling(self : Node) -> Node? {
  opt_node(previous_sibling_raw(self))
}

///|
pub extern "js" fn Node::child_count(self : Node) -> Int32 = "(n) => n.childNodes.length"

///|
pub extern "js" fn Node::child_at(self : Node, i : Int32) -> Node = "(n, i) => n.childNodes[i]"

///|
pub extern "js" fn Node::children_count(self : Node) -> Int32 = "(n) => n.children.length"

///|
pub extern "js" fn Node::element_child_at(self : Node, i : Int32) -> Node = "(n, i) => n.children[i]"

///|
pub extern "js" fn Node::node_type(self : Node) -> Int32 = "(n) => n.nodeType"

///|
pub extern "js" fn Node::node_name(self : Node) -> String = "(n) => n.nodeName"

///|
pub extern "js" fn Node::node_value(self : Node) -> String = "(n) => n.nodeValue || ''"

///|
pub extern "js" fn Node::set_node_value(self : Node, v : String) -> Unit = "(n, v) => { n.nodeValue = v }"

///|
pub extern "js" fn Node::is_connected(self : Node) -> Bool = "(n) => !!n.isConnected"

///|
extern "js" fn host_raw(n : Node) -> JsVal = "(n) => n.host"

///|
pub fn Node::host(self : Node) -> Node? {
  opt_node(host_raw(self))
}

///|
pub extern "js" fn Node::append_child(self : Node, child : Node) -> Node = "(n, c) => n.appendChild(c)"

///|
pub extern "js" fn Node::remove_child(self : Node, child : Node) -> Node = "(n, c) => n.removeChild(c)"

///|
pub extern "js" fn Node::insert_before(
  self : Node,
  child : Node,
  before : Node,
) -> Node = "(n, c, b) => n.insertBefore(c, b)"

///|
pub extern "js" fn Node::replace_child(
  self : Node,
  child : Node,
  old : Node,
) -> Node = "(n, c, o) => n.replaceChild(c, o)"

///|
pub extern "js" fn Node::contains_node(self : Node, other : Node) -> Bool = "(p, c) => { if (c.nodeType == 3) c = c.parentNode; if (p.contains) return p.contains(c); do { if (c.nodeType == 11) c = c.host; if (c == p) return true } while (c = c.parentNode); return false }"

///|
extern "js" fn root_node_raw(n : Node) -> JsVal = "(n) => n.getRootNode ? n.getRootNode() : n.ownerDocument"

///|
pub fn Node::root_node(self : Node) -> Node {
  match opt_node(root_node_raw(self)) {
    Some(r) => r
    None => self.owner_document()
  }
}

///|
extern "js" fn active_element_raw(root : Node) -> JsVal =
  #|(root) => {
  #|  let doc = root.ownerDocument || root, a
  #|  try { a = root.activeElement } catch (e) { a = doc.body || null }
  #|  while (a && a.shadowRoot && a.shadowRoot.activeElement) a = a.shadowRoot.activeElement
  #|  return a
  #|}

///|
/// The active (focused) element within a document or shadow root.
pub fn Node::active_element(self : Node) -> Node? {
  opt_node(active_element_raw(self))
}

// ---- Attributes, classes, style ---------------------------------------------

///|
pub extern "js" fn Node::class_name(self : Node) -> String = "(n) => (typeof n.className == 'string' ? n.className : (n.getAttribute && n.getAttribute('class')) || '')"

///|
pub extern "js" fn Node::set_class_name(self : Node, c : String) -> Unit = "(n, c) => { n.className = c }"

///|
pub extern "js" fn Node::set_attribute(
  self : Node,
  name : String,
  v : String,
) -> Unit = "(n, k, v) => n.setAttribute(k, v)"

///|
extern "js" fn get_attribute_raw(n : Node, name : String) -> JsVal = "(n, k) => n.getAttribute ? n.getAttribute(k) : null"

///|
pub fn Node::get_attribute(self : Node, name : String) -> String? {
  let v = get_attribute_raw(self, name)
  if v.is_nullish() {
    None
  } else {
    Some(v.as_string())
  }
}

///|
pub extern "js" fn Node::remove_attribute(self : Node, name : String) -> Unit = "(n, k) => n.removeAttribute(k)"

///|
pub extern "js" fn Node::set_style(
  self : Node,
  prop : String,
  v : String,
) -> Unit = "(n, k, v) => { n.style[k] = v }"

///|
pub extern "js" fn Node::get_style(self : Node, prop : String) -> String = "(n, k) => n.style[k] || ''"

///|
pub extern "js" fn Node::set_css_text(self : Node, v : String) -> Unit = "(n, v) => { n.style.cssText = v }"

///|
pub extern "js" fn Node::get_css_text(self : Node) -> String = "(n) => n.style.cssText"

///|
pub extern "js" fn Node::text_content(self : Node) -> String = "(n) => n.textContent || ''"

///|
pub extern "js" fn Node::set_text_content(self : Node, t : String) -> Unit = "(n, t) => { n.textContent = t }"

///|
pub extern "js" fn Node::inner_text(self : Node) -> String = "(n) => n.innerText || ''"

///|
pub extern "js" fn Node::set_inner_html(self : Node, t : String) -> Unit = "(n, t) => { n.innerHTML = t }"

///|
pub extern "js" fn Node::inner_html(self : Node) -> String = "(n) => n.innerHTML"

///|
pub extern "js" fn Node::get_prop(self : Node, name : String) -> JsVal = "(n, k) => n[k]"

///|
pub extern "js" fn Node::set_prop(
  self : Node,
  name : String,
  v : JsVal,
) -> Unit = "(n, k, v) => { n[k] = v }"

///|
pub extern "js" fn Node::set_bool_prop(
  self : Node,
  name : String,
  v : Bool,
) -> Unit = "(n, k, v) => { n[k] = v }"

///|
pub extern "js" fn Node::get_bool_prop(self : Node, name : String) -> Bool = "(n, k) => !!n[k]"

///|
pub extern "js" fn Node::has_prop(self : Node, name : String) -> Bool = "(n, k) => k in n"

///|
pub extern "js" fn Node::set_tab_index(self : Node, i : Int32) -> Unit = "(n, i) => { n.tabIndex = i }"

///|
pub extern "js" fn Node::tab_index(self : Node) -> Int32 = "(n) => n.tabIndex"

///|
pub extern "js" fn Node::set_draggable(self : Node, b : Bool) -> Unit = "(n, b) => { n.draggable = b }"

///|
pub extern "js" fn Node::set_content_editable(self : Node, v : String) -> Unit = "(n, v) => { n.contentEditable = v }"

///|
pub extern "js" fn Node::set_spellcheck(self : Node, v : Bool) -> Unit = "(n, v) => { n.spellcheck = v }"

// ---- Geometry ----------------------------------------------------------------

///|
pub extern "js" fn Node::offset_width(self : Node) -> Double = "(n) => n.offsetWidth"

///|
pub extern "js" fn Node::offset_height(self : Node) -> Double = "(n) => n.offsetHeight"

///|
pub extern "js" fn Node::offset_left(self : Node) -> Double = "(n) => n.offsetLeft"

///|
pub extern "js" fn Node::offset_top(self : Node) -> Double = "(n) => n.offsetTop"

///|
pub extern "js" fn Node::client_width(self : Node) -> Double = "(n) => n.clientWidth"

///|
pub extern "js" fn Node::client_height(self : Node) -> Double = "(n) => n.clientHeight"

///|
pub extern "js" fn Node::scroll_width(self : Node) -> Double = "(n) => n.scrollWidth"

///|
pub extern "js" fn Node::scroll_height(self : Node) -> Double = "(n) => n.scrollHeight"

///|
pub extern "js" fn Node::scroll_top(self : Node) -> Double = "(n) => n.scrollTop"

///|
pub extern "js" fn Node::set_scroll_top(self : Node, v : Double) -> Unit = "(n, v) => { n.scrollTop = v }"

///|
pub extern "js" fn Node::scroll_left(self : Node) -> Double = "(n) => n.scrollLeft"

///|
pub extern "js" fn Node::set_scroll_left(self : Node, v : Double) -> Unit = "(n, v) => { n.scrollLeft = v }"

///|
pub extern "js" fn Node::get_bounding_client_rect(self : Node) -> Rect = "(n) => n.getBoundingClientRect()"

///|
pub extern "js" fn Node::client_rect_count(self : Node) -> Int32 = "(n) => n.getClientRects().length"

///|
pub extern "js" fn Node::client_rect_at(self : Node, i : Int32) -> Rect = "(n, i) => n.getClientRects()[i]"

///|
pub extern "js" fn Node::scroll_into_view(self : Node, top : Bool) -> Unit = "(n, t) => n.scrollIntoView(t)"

///|
pub extern "js" fn Rect::left(self : Rect) -> Double = "(r) => r.left"

///|
pub extern "js" fn Rect::right(self : Rect) -> Double = "(r) => r.right"

///|
pub extern "js" fn Rect::top(self : Rect) -> Double = "(r) => r.top"

///|
pub extern "js" fn Rect::bottom(self : Rect) -> Double = "(r) => r.bottom"

///|
pub extern "js" fn Rect::is_nullish(self : Rect) -> Bool = "(r) => r == null"

// ---- Focus and inputs ----------------------------------------------------------

///|
pub extern "js" fn Node::focus(self : Node) -> Unit = "(n) => n.focus()"

///|
pub extern "js" fn Node::focus_prevent_scroll(self : Node) -> Unit = "(n) => n.focus({preventScroll: true})"

///|
pub extern "js" fn Node::blur(self : Node) -> Unit = "(n) => n.blur()"

///|
pub extern "js" fn Node::value(self : Node) -> String = "(n) => n.value"

///|
pub extern "js" fn Node::set_value(self : Node, v : String) -> Unit = "(n, v) => { n.value = v }"

///|
pub extern "js" fn Node::selection_start(self : Node) -> Int32 = "(n) => n.selectionStart"

///|
pub extern "js" fn Node::selection_end(self : Node) -> Int32 = "(n) => n.selectionEnd"

///|
pub extern "js" fn Node::set_selection_start(self : Node, v : Int32) -> Unit = "(n, v) => { n.selectionStart = v }"

///|
pub extern "js" fn Node::set_selection_end(self : Node, v : Int32) -> Unit = "(n, v) => { n.selectionEnd = v }"

///|
pub extern "js" fn Node::has_selection(self : Node) -> Bool = "(te) => { try { return te.selectionStart != te.selectionEnd } catch (e) { return false } }"

///|
pub extern "js" fn Node::select_input(self : Node) -> Unit = "(n) => { try { n.select() } catch (e) {} }"

///|
pub extern "js" fn Node::click(self : Node) -> Unit = "(n) => n.click()"

///|
pub extern "js" fn Node::dispatch_event_type(self : Node, ty : String) -> Unit = "(n, t) => { const e = n.ownerDocument.createEvent('Event'); e.initEvent(t, true, true); n.dispatchEvent(e) }"

// ---- Events ----------------------------------------------------------------------

///|
pub extern "js" fn Node::add_event_listener(
  self : Node,
  ty : String,
  f : (Event) -> Unit,
) -> Unit = "(n, t, f) => n.addEventListener(t, f, false)"

///|
pub extern "js" fn Node::add_event_listener_opts(
  self : Node,
  ty : String,
  f : (Event) -> Unit,
  passive : Bool,
) -> Unit = "(n, t, f, p) => n.addEventListener(t, f, {passive: p})"

///|
pub extern "js" fn Node::remove_event_listener(
  self : Node,
  ty : String,
  f : (Event) -> Unit,
) -> Unit = "(n, t, f) => n.removeEventListener(t, f, false)"

///|
pub extern "js" fn Event::type_(self : Event) -> String = "(e) => e.type"

///|
pub extern "js" fn Event::prevent_default(self : Event) -> Unit = "(e) => { if (e.preventDefault) e.preventDefault(); else e.returnValue = false }"

///|
pub extern "js" fn Event::stop_propagation(self : Event) -> Unit = "(e) => { if (e.stopPropagation) e.stopPropagation(); else e.cancelBubble = true }"

///|
pub extern "js" fn Event::default_prevented(self : Event) -> Bool = "(e) => e.defaultPrevented != null ? !!e.defaultPrevented : e.returnValue == false"

///|
pub fn Event::stop(self : Event) -> Unit {
  self.prevent_default()
  self.stop_propagation()
}

///|
pub extern "js" fn Event::target(self : Event) -> Node = "(e) => e.target || e.srcElement"

///|
pub extern "js" fn Event::codemirror_ignore(self : Event) -> Bool = "(e) => !!e.codemirrorIgnore"

///|
pub extern "js" fn Event::set_codemirror_ignore(self : Event, v : Bool) -> Unit = "(e, v) => { e.codemirrorIgnore = v }"

///|
pub extern "js" fn Event::key_code(self : Event) -> Int32 = "(e) => e.keyCode | 0"

///|
pub extern "js" fn Event::char_code(self : Event) -> Int32 = "(e) => e.charCode == null ? (e.keyCode | 0) : (e.charCode | 0)"

///|
pub extern "js" fn Event::raw_char_code(self : Event) -> Int32 = "(e) => e.charCode | 0"

///|
pub extern "js" fn Event::key(self : Event) -> String = "(e) => e.key || ''"

///|
pub extern "js" fn Event::code(self : Event) -> String = "(e) => e.code || ''"

///|
pub extern "js" fn Event::alt_key(self : Event) -> Bool = "(e) => !!e.altKey"

///|
pub extern "js" fn Event::ctrl_key(self : Event) -> Bool = "(e) => !!e.ctrlKey"

///|
pub extern "js" fn Event::shift_key(self : Event) -> Bool = "(e) => !!e.shiftKey"

///|
pub extern "js" fn Event::meta_key(self : Event) -> Bool = "(e) => !!e.metaKey"

///|
pub extern "js" fn Event::alt_graph_key(self : Event) -> Bool = "(e) => !!e.altGraphKey"

///|
pub extern "js" fn Event::get_modifier_state(self : Event, k : String) -> Bool = "(e, k) => !!(e.getModifierState && e.getModifierState(k))"

///|
pub extern "js" fn Event::client_x(self : Event) -> Double = "(e) => e.clientX"

///|
pub extern "js" fn Event::client_y(self : Event) -> Double = "(e) => e.clientY"

///|
pub extern "js" fn Event::has_client_x(self : Event) -> Bool = "(e) => e.clientX != null"

///|
pub extern "js" fn Event::button(self : Event) -> Int32 = "(e) => e.button | 0"

///|
pub extern "js" fn Event::buttons(self : Event) -> Int32 = "(e) => e.buttons == null ? -1 : e.buttons"

///|
pub extern "js" fn Event::which(self : Event) -> Int32 = "(e) => e.which == null ? -1 : e.which"

///|
pub extern "js" fn Event::detail(self : Event) -> Int32 = "(e) => e.detail | 0"

///|
pub extern "js" fn Event::touch_count(self : Event) -> Int32 = "(e) => e.touches ? e.touches.length : 0"

///|
pub extern "js" fn Event::touch_client_x(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].clientX"

///|
pub extern "js" fn Event::touch_client_y(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].clientY"

///|
pub extern "js" fn Event::touch_radius_x(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].radiusX || 0"

///|
pub extern "js" fn Event::touch_radius_y(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].radiusY || 0"

///|
pub extern "js" fn Event::wheel_delta_x(self : Event) -> Double = "(e) => { let dx = e.wheelDeltaX; if (dx == null && e.detail && e.axis == e.HORIZONTAL_AXIS) dx = e.detail; else if (dx == null) dx = e.wheelDelta; return dx || 0 }"

///|
pub extern "js" fn Event::wheel_delta_y(self : Event) -> Double = "(e) => { let dy = e.wheelDeltaY; if (dy == null && e.detail && e.axis == e.VERTICAL_AXIS) dy = e.detail; else if (dy == null) dy = e.wheelDelta; return dy || 0 }"

///|
pub extern "js" fn Event::delta_x(self : Event) -> Double = "(e) => e.deltaX || 0"

///|
pub extern "js" fn Event::delta_y(self : Event) -> Double = "(e) => e.deltaY || 0"

///|
pub extern "js" fn Event::delta_mode(self : Event) -> Int32 = "(e) => e.deltaMode || 0"

///|
pub extern "js" fn Event::has_delta(self : Event) -> Bool = "(e) => e.deltaX != null || e.deltaY != null"

///|
pub extern "js" fn Event::input_type(self : Event) -> String = "(e) => e.inputType || ''"

///|
pub extern "js" fn Event::data(self : Event) -> String = "(e) => e.data || ''"

///|
pub extern "js" fn Event::is_composing(self : Event) -> Bool = "(e) => !!e.isComposing"

///|
pub extern "js" fn Event::new_fake(ty : String) -> Event = "(t) => ({type: t, defaultPrevented: false, preventDefault() { this.defaultPrevented = true }, stopPropagation() {}})"

///|
pub extern "js" fn Event::has_data_transfer(self : Event) -> Bool = "(e) => !!e.dataTransfer"

///|
pub extern "js" fn Event::data_transfer_get(
  self : Event,
  ty : String,
) -> String = "(e, t) => { try { return e.dataTransfer.getData(t) || '' } catch (x) { return '' } }"

///|
pub extern "js" fn Event::data_transfer_set(
  self : Event,
  ty : String,
  v : String,
) -> Unit = "(e, t, v) => { e.dataTransfer.setData(t, v) }"

///|
pub extern "js" fn Event::data_transfer_set_drag_image(
  self : Event,
  img : Node,
) -> Unit = "(e, i) => { if (e.dataTransfer.setDragImage) e.dataTransfer.setDragImage(i, 0, 0) }"

///|
pub extern "js" fn Event::data_transfer_set_effect(
  self : Event,
  eff : String,
) -> Unit = "(e, v) => { e.dataTransfer.effectAllowed = v }"

///|
pub extern "js" fn Event::data_transfer_file_count(self : Event) -> Int32 = "(e) => e.dataTransfer && e.dataTransfer.files ? e.dataTransfer.files.length : 0"

///|
pub extern "js" fn Event::clipboard_has(self : Event) -> Bool = "(e) => !!e.clipboardData"

///|
pub extern "js" fn Event::clipboard_get(self : Event, ty : String) -> String = "(e, t) => { try { return e.clipboardData.getData(t) || '' } catch (x) { return '' } }"

///|
pub extern "js" fn Event::clipboard_set(
  self : Event,
  ty : String,
  v : String,
) -> Bool = "(e, t, v) => { const cd = e.clipboardData; if (!cd) return false; cd.clearData(); cd.setData(t, v); return cd.getData(t) == v }"

///|
pub extern "js" fn Event::page_x(self : Event) -> Double = "(e) => e.pageX || 0"

///|
pub extern "js" fn Event::page_y(self : Event) -> Double = "(e) => e.pageY || 0"

// ---- Ranges and selection ---------------------------------------------------

///|
pub extern "js" fn range_on(
  node : Node,
  start : Int32,
  end : Int32,
  end_node : Node,
) -> DomRange = "(n, s, e, en) => { const r = (n.ownerDocument || n).createRange(); r.setEnd(en, e); r.setStart(n, s); return r }"

///|
pub extern "js" fn DomRange::get_bounding_client_rect(self : DomRange) -> Rect = "(r) => r.getBoundingClientRect()"

///|
pub extern "js" fn DomRange::client_rect_count(self : DomRange) -> Int32 = "(r) => r.getClientRects().length"

///|
pub extern "js" fn DomRange::client_rect_at(self : DomRange, i : Int32) -> Rect = "(r, i) => r.getClientRects()[i]"

///|
pub extern "js" fn DomRange::collapse(self : DomRange, to_start : Bool) -> Unit = "(r, b) => r.collapse(b)"

///|
pub extern "js" fn DomRange::set_start(
  self : DomRange,
  n : Node,
  off : Int32,
) -> Unit = "(r, n, o) => r.setStart(n, o)"

///|
pub extern "js" fn DomRange::set_end(
  self : DomRange,
  n : Node,
  off : Int32,
) -> Unit = "(r, n, o) => r.setEnd(n, o)"

///|
pub extern "js" fn DomRange::start_container(self : DomRange) -> Node = "(r) => r.startContainer"

///|
pub extern "js" fn DomRange::start_offset(self : DomRange) -> Int32 = "(r) => r.startOffset"

///|
pub extern "js" fn DomRange::end_container(self : DomRange) -> Node = "(r) => r.endContainer"

///|
pub extern "js" fn DomRange::end_offset(self : DomRange) -> Int32 = "(r) => r.endOffset"

///|
pub extern "js" fn DomSelection::range_count(self : DomSelection) -> Int32 = "(s) => s ? s.rangeCount : 0"

///|
pub extern "js" fn DomSelection::get_range_at(
  self : DomSelection,
  i : Int32,
) -> DomRange = "(s, i) => s.getRangeAt(i)"

///|
pub extern "js" fn DomSelection::remove_all_ranges(self : DomSelection) -> Unit = "(s) => s.removeAllRanges()"

///|
pub extern "js" fn DomSelection::add_range(
  self : DomSelection,
  r : DomRange,
) -> Unit = "(s, r) => s.addRange(r)"

///|
pub extern "js" fn DomSelection::extend_to(
  self : DomSelection,
  n : Node,
  off : Int32,
) -> Unit = "(s, n, o) => s.extend(n, o)"

///|
pub extern "js" fn DomSelection::has_extend(self : DomSelection) -> Bool = "(s) => !!s.extend"

///|
extern "js" fn sel_node_raw(s : DomSelection, which : String) -> JsVal = "(s, w) => s ? s[w] : null"

///|
pub fn DomSelection::anchor_node(self : DomSelection) -> Node? {
  opt_node(sel_node_raw(self, "anchorNode"))
}

///|
pub fn DomSelection::focus_node(self : DomSelection) -> Node? {
  opt_node(sel_node_raw(self, "focusNode"))
}

///|
pub extern "js" fn DomSelection::anchor_offset(self : DomSelection) -> Int32 = "(s) => s ? s.anchorOffset : 0"

///|
pub extern "js" fn DomSelection::focus_offset(self : DomSelection) -> Int32 = "(s) => s ? s.focusOffset : 0"

///|
pub extern "js" fn DomSelection::is_nullish(self : DomSelection) -> Bool = "(s) => s == null"

///|
extern "js" fn shadow_root_raw(n : Node) -> JsVal = "(n) => n.shadowRoot"

///|
pub fn Node::shadow_root(self : Node) -> Node? {
  opt_node(shadow_root_raw(self))
}

///|
/// `getSelection` on a document or shadow root.
pub extern "js" fn Node::get_selection(self : Node) -> DomSelection = "(n) => n.getSelection ? n.getSelection() : (n.ownerDocument || n).defaultView.getSelection()"

// ---- Browser detection ---------------------------------------------------------

///|
pub extern "js" fn user_agent() -> String = "() => typeof navigator == 'undefined' ? '' : navigator.userAgent"

///|
pub extern "js" fn platform() -> String = "() => typeof navigator == 'undefined' ? '' : navigator.platform"

///|
pub extern "js" fn vendor() -> String = "() => typeof navigator == 'undefined' ? '' : navigator.vendor"

///|
pub extern "js" fn max_touch_points() -> Int32 = "() => typeof navigator == 'undefined' ? 0 : (navigator.maxTouchPoints | 0)"

///|
pub extern "js" fn exec_command(doc : Node, cmd : String) -> Bool = "(d, c) => { try { return d.execCommand(c) } catch (e) { return false } }"

///|
pub extern "js" fn Event::touch_page_x(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].pageX"

///|
pub extern "js" fn Event::touch_page_y(self : Event, i : Int32) -> Double = "(e, i) => e.touches[i].pageY"

///|
pub extern "js" fn DomSelection::collapse(
  self : DomSelection,
  n : Node,
  off : Int32,
) -> Unit = "(s, n, o) => s.collapse(n, o)"

///|
pub extern "js" fn DomRange::collapsed(self : DomRange) -> Bool = "(r) => r.collapsed"

///|
pub extern "js" fn DomRange::common_ancestor(self : DomRange) -> Node = "(r) => r.commonAncestorContainer"

///|
pub extern "js" fn try_range_on(
  node : Node,
  start : Int32,
  end : Int32,
  end_node : Node,
) -> JsVal = "(n, s, e, en) => { try { const r = (n.ownerDocument || n).createRange(); r.setEnd(en, e); r.setStart(n, s); return r } catch (x) { return null } }"

///|
pub fn DomRange::from_jsval(v : JsVal) -> DomRange = "%identity"

///|
pub extern "js" fn Event::fake_key_down(code : Int32) -> Event = "(c) => ({type: 'keydown', keyCode: c, preventDefault() {}, stopPropagation() {}, target: null})"

///|
pub extern "js" fn Event::has_target(self : Event) -> Bool = "(e) => !!(e.target || e.srcElement)"
