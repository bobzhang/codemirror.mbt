// Feature detection.

///|
let zwsp_supported : Ref[Bool?] = { val: None, }

///|
fn zero_width_element(measure : @js.Node) -> @js.Node {
  if zwsp_supported.val is None {
    let probe = elt("span", text="\u{200b}")
    ignore(
      remove_children_and_add(
        measure,
        elt("span", children=[probe, text_node("x")]),
      ),
    )
    if measure.first_child().unwrap().offset_height() != 0.0 {
      zwsp_supported.val = Some(
        probe.offset_width() <= 1.0 && probe.offset_height() > 2.0,
      )
    }
  }
  let node = if zwsp_supported.val == Some(true) {
    elt("span", text="\u{200b}")
  } else {
    elt(
      "span",
      text="\u{a0}",
      style="display: inline-block; width: 1px; margin-right: -1px",
    )
  }
  node.set_attribute("cm-text", "")
  node
}

///|
let bad_bidi_rects : Ref[Bool?] = { val: None, }

///|
fn has_bad_bidi_rects(measure : @js.Node) -> Bool {
  match bad_bidi_rects.val {
    Some(b) => return b
    None => ()
  }
  let txt = remove_children_and_add(measure, text_node("A\u{62e}A"))
  let r0 = @js.range_on(txt, 0, 1, txt).get_bounding_client_rect()
  let r1 = @js.range_on(txt, 1, 2, txt).get_bounding_client_rect()
  ignore(remove_children(measure))
  if r0.is_nullish() || r0.left() == r0.right() {
    return false
  }
  let b = r1.right() - r0.right() < 3.0
  bad_bidi_rects.val = Some(b)
  b
}

///|
let drag_and_drop : Bool = true
