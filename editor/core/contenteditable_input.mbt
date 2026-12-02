// CONTENTEDITABLE INPUT STYLE

///|
priv struct ComposingState {
  data : String
  mut done : Bool
}

///|
priv struct ContentEditableInput {
  cm : Editor
  mut last_anchor_node : @js.Node?
  mut last_anchor_offset : Int32
  mut last_focus_node : @js.Node?
  mut last_focus_offset : Int32
  polling : Delayed
  mut composing : ComposingState?
  mut grace_period : Int32?
  mut read_dom_timeout : Int32?
  mut div : @js.Node?
}

///|
fn ContentEditableInput::new(cm : Editor) -> ContentEditableInput {
  {
    cm,
    last_anchor_node: None,
    last_anchor_offset: 0,
    last_focus_node: None,
    last_focus_offset: 0,
    polling: Delayed::new(),
    composing: None,
    grace_period: None,
    read_dom_timeout: None,
    div: None,
  }
}

///|
fn ContentEditableInput::d(self : ContentEditableInput) -> @js.Node {
  self.div.unwrap()
}

///|
let widget_class_re : @js.RegExp = @js.RegExp::new(
  "\\bCodeMirror-(?:line)?widget\\b",
)

///|
fn ContentEditableInput::belongs_to_input(
  self : ContentEditableInput,
  e : @js.Event,
) -> Bool {
  let mut t : @js.Node? = Some(e.target())
  while t is Some(n) {
    if n == self.d() {
      return true
    }
    if widget_class_re.matches(n.class_name()) {
      break
    }
    t = n.parent_node()
  }
  false
}

///|
fn ContentEditableInput::on_copy_cut(
  self : ContentEditableInput,
  e : @js.Event,
) -> Unit {
  let cm = self.cm
  if !self.belongs_to_input(e) || signal_dom_event(cm, e) {
    return
  }
  if cm.doc.something_selected() {
    set_last_copied(false, cm.doc.get_selections())
    if e.type_() == "cut" {
      cm.doc.replace_selection("", origin="cut")
    }
  } else if !cm.options.line_wise_copy_cut {
    return
  } else {
    let (text, ranges) = @model.copyable_ranges(cm.doc)
    set_last_copied(true, text)
    if e.type_() == "cut" {
      cm.operation(() => {
        cm.doc.set_selections(ranges, primary=0, scroll=false)
        cm.doc.replace_selection("", origin="cut")
      })
    }
  }
  let content = last_copied.val.unwrap().text.join("\n")
  if e.clipboard_has() {
    // iOS exposes the clipboard API, but seems to discard content inserted
    // into it
    if e.clipboard_set("Text", content) {
      e.prevent_default()
      return
    }
  }
  // Old-fashioned briefly-focus-a-textarea hack
  let kludge = hidden_textarea()
  let te = kludge.first_child().unwrap()
  disable_browser_magic(te, false, false, false)
  match cm.display.line_space.first_child() {
    Some(fc) => ignore(cm.display.line_space.insert_before(kludge, fc))
    None => ignore(cm.display.line_space.append_child(kludge))
  }
  te.set_value(content)
  let had_focus = active_elt(self.d().root_node())
  select_input(te)
  ignore(
    @js.set_timeout(
      () => {
        ignore(cm.display.line_space.remove_child(kludge))
        match had_focus {
          Some(h) => {
            h.focus()
            if h == self.d() {
              InputStyle::show_primary_selection(self)
            }
          }
          None => ()
        }
      },
      50,
    ),
  )
}

///|
impl InputStyle for ContentEditableInput with fn init(self, display) {
  let cm = self.cm
  let div = display.line_div
  self.div = Some(div)
  div.set_content_editable("true")
  disable_browser_magic(
    div,
    cm.options.spellcheck,
    cm.options.autocorrect,
    cm.options.autocapitalize,
  )
  div.add_event_listener("paste", e => {
    if !self.belongs_to_input(e) ||
      signal_dom_event(cm, e) ||
      handle_paste(e, cm) {
      return
    }
  })
  div.add_event_listener("compositionstart", e => {
    self.composing = Some({ data: e.data(), done: false, })
  })
  div.add_event_listener("compositionupdate", e => {
    if self.composing is None {
      self.composing = Some({ data: e.data(), done: false, })
    }
  })
  div.add_event_listener("compositionend", e => {
    match self.composing {
      Some(c) => {
        if e.data() != c.data {
          self.read_from_dom_soon()
        }
        c.done = true
      }
      None => ()
    }
  })
  div.add_event_listener("touchstart", _ => self.force_composition_end())
  div.add_event_listener("input", _ => {
    if self.composing is None {
      self.read_from_dom_soon()
    }
  })
  div.add_event_listener("copy", e => self.on_copy_cut(e))
  div.add_event_listener("cut", e => self.on_copy_cut(e))
}

///|
impl InputStyle for ContentEditableInput with fn screen_reader_label_changed(
  self,
  label,
) {
  match label {
    Some(l) => self.d().set_attribute("aria-label", l)
    None => self.d().remove_attribute("aria-label")
  }
}

///|
impl InputStyle for ContentEditableInput with fn prepare_selection(self) {
  let result = prepare_selection_default(self.cm, primary=false)
  result.focus = match active_elt(self.d().root_node()) {
    Some(a) => a == self.d()
    None => false
  }
  result
}

///|
impl InputStyle for ContentEditableInput with fn show_selection(
  self,
  info,
  take_focus,
) {
  if self.cm.display.view.length() == 0 {
    return
  }
  if info.focus || take_focus {
    InputStyle::show_primary_selection(self)
  }
  ignore(remove_children_and_add(self.cm.display.cursor_div, info.cursors))
  ignore(remove_children_and_add(self.cm.display.selection_div, info.selection))
}

///|
fn ContentEditableInput::get_selection(
  self : ContentEditableInput,
) -> @js.DomSelection {
  self.cm.display.wrapper.owner_document().get_selection()
}

///|
impl InputStyle for ContentEditableInput with fn show_primary_selection(self) {
  let sel = self.get_selection()
  let cm = self.cm
  let prim = cm.doc.sel.primary()
  let from = prim.from()
  let to = prim.to()
  if cm.display.view_to == cm.display.view_from ||
    from.line >= cm.display.view_to ||
    to.line < cm.display.view_from {
    sel.remove_all_ranges()
    return
  }
  let cur_anchor = dom_to_pos(cm, sel.anchor_node(), sel.anchor_offset())
  let cur_focus = dom_to_pos(cm, sel.focus_node(), sel.focus_offset())
  match (cur_anchor, cur_focus) {
    (Some((ca, false)), Some((cf, false))) =>
      if cmp(min_pos(ca, cf), from) == 0 && cmp(max_pos(ca, cf), to) == 0 {
        return
      }
    _ => ()
  }
  let view = cm.display.view
  let start = match
    (if from.line >= cm.display.view_from {
      pos_to_dom(cm, from)
    } else {
      None
    }) {
    Some(s) => Some(s)
    None => Some((view[0].measure.unwrap().map[0].node, 0))
  }
  let end = match
    (if to.line < cm.display.view_to { pos_to_dom(cm, to) } else { None }) {
    Some(e) => Some(e)
    None => {
      let measure = lst(view).measure.unwrap()
      let map = if measure.maps.length() > 0 {
        lst(measure.maps)
      } else {
        measure.map
      }
      let last = lst(map)
      Some((last.node, last.end - last.start))
    }
  }
  guard (start, end) is (Some((sn, so)), Some((en, eo))) else {
    sel.remove_all_ranges()
    return
  }
  let old = if sel.range_count() > 0 { Some(sel.get_range_at(0)) } else { None }
  let rng_v = @js.try_range_on(sn, so, eo, en)
  if !rng_v.is_nullish() {
    let rng = @js.DomRange::from_jsval(rng_v)
    if !gecko && cm.state.focused {
      sel.collapse(sn, so)
      if !rng.collapsed() {
        sel.remove_all_ranges()
        sel.add_range(rng)
      }
    } else {
      sel.remove_all_ranges()
      sel.add_range(rng)
    }
    match old {
      Some(o) => if sel.anchor_node() is None { sel.add_range(o) }
      None => if gecko { self.start_grace_period() }
    }
  }
  self.remember_selection()
}

///|
fn ContentEditableInput::start_grace_period(
  self : ContentEditableInput,
) -> Unit {
  match self.grace_period {
    Some(g) => @js.clear_timeout(g)
    None => ()
  }
  self.grace_period = Some(
    @js.set_timeout(
      () => {
        self.grace_period = None
        if self.selection_changed() {
          self.cm.operation(() => {
            self.cm.cur_op.unwrap().selection_changed = true
          })
        }
      },
      20,
    ),
  )
}

///|
fn ContentEditableInput::remember_selection(
  self : ContentEditableInput,
) -> Unit {
  let sel = self.get_selection()
  self.last_anchor_node = sel.anchor_node()
  self.last_anchor_offset = sel.anchor_offset()
  self.last_focus_node = sel.focus_node()
  self.last_focus_offset = sel.focus_offset()
}

///|
fn ContentEditableInput::selection_in_editor(
  self : ContentEditableInput,
) -> Bool {
  let sel = self.get_selection()
  if sel.range_count() == 0 {
    return false
  }
  let node = sel.get_range_at(0).common_ancestor()
  contains(self.d(), node)
}

///|
impl InputStyle for ContentEditableInput with fn focus(self) {
  if self.cm.options.read_only != "nocursor" {
    let active_is_div = match active_elt(self.d().root_node()) {
      Some(a) => a == self.d()
      None => false
    }
    if !self.selection_in_editor() || !active_is_div {
      InputStyle::show_selection(
        self,
        InputStyle::prepare_selection(self),
        true,
      )
    }
    self.d().focus()
  }
}

///|
impl InputStyle for ContentEditableInput with fn blur(self) {
  self.d().blur()
}

///|
impl InputStyle for ContentEditableInput with fn get_field(self) {
  self.d()
}

///|
impl InputStyle for ContentEditableInput with fn supports_touch(_) {
  true
}

///|
impl InputStyle for ContentEditableInput with fn received_focus(self) {
  if self.selection_in_editor() {
    ignore(@js.set_timeout(() => self.poll_selection(), 20))
  } else {
    run_in_op(self.cm, () => self.cm.cur_op.unwrap().selection_changed = true)
  }
  fn poll() -> Unit {
    if self.cm.state.focused {
      self.poll_selection()
      self.polling.set(self.cm.options.poll_interval, poll)
    }
  }

  self.polling.set(self.cm.options.poll_interval, poll)
}

///|
fn opt_node_eq(a : @js.Node?, b : @js.Node?) -> Bool {
  match (a, b) {
    (Some(x), Some(y)) => x == y
    (None, None) => true
    _ => false
  }
}

///|
fn ContentEditableInput::selection_changed(self : ContentEditableInput) -> Bool {
  let sel = self.get_selection()
  !opt_node_eq(sel.anchor_node(), self.last_anchor_node) ||
  sel.anchor_offset() != self.last_anchor_offset ||
  !opt_node_eq(sel.focus_node(), self.last_focus_node) ||
  sel.focus_offset() != self.last_focus_offset
}

///|
fn ContentEditableInput::poll_selection(self : ContentEditableInput) -> Unit {
  if self.read_dom_timeout is Some(_) ||
    self.grace_period is Some(_) ||
    !self.selection_changed() {
    return
  }
  let sel = self.get_selection()
  let cm = self.cm
  // On Android Chrome, backspacing into an uneditable block element will
  // put the cursor in that element, and then hide the virtual keyboard.
  // This simulates a backspace press in this case.
  if android &&
    chrome &&
    cm.display.gutter_specs.length() > 0 &&
    is_in_gutter(sel.anchor_node()) {
    cm.trigger_on_key_down(@js.Event::fake_key_down(8))
    InputStyle::blur(self)
    InputStyle::focus(self)
    return
  }
  if self.composing is Some(_) {
    return
  }
  self.remember_selection()
  let anchor = dom_to_pos(cm, sel.anchor_node(), sel.anchor_offset())
  let head = dom_to_pos(cm, sel.focus_node(), sel.focus_offset())
  match (anchor, head) {
    (Some((a, ab)), Some((h, hb))) =>
      run_in_op(cm, () => {
        set_selection(cm.doc, simple_selection(a, head=h), scroll=false)
        if ab || hb {
          cm.cur_op.unwrap().selection_changed = true
        }
      })
    _ => ()
  }
}

///|
let zwsp_start_re : @js.RegExp = @js.RegExp::new("^\\u200b+")

///|
let zwsp_end_re : @js.RegExp = @js.RegExp::new("\\u200b+$")

///|
fn ContentEditableInput::poll_content(self : ContentEditableInput) -> Bool {
  match self.read_dom_timeout {
    Some(t) => {
      @js.clear_timeout(t)
      self.read_dom_timeout = None
    }
    None => ()
  }
  let cm = self.cm
  let display = cm.display
  let sel = cm.doc.sel.primary()
  let mut from = sel.from()
  let mut to = sel.to()
  if from.ch == 0 && from.line > cm.doc.first_line() {
    from = Pos::new(
      from.line - 1,
      get_line(cm.doc, from.line - 1).text.length(),
    )
  }
  if to.ch == get_line(cm.doc, to.line).text.length() &&
    to.line < cm.doc.last_line() {
    to = Pos::new(to.line + 1, 0)
  }
  if from.line < display.view_from || to.line > display.view_to - 1 {
    return false
  }
  let from_index = if from.line == display.view_from {
    0
  } else {
    find_view_index(cm, from.line)
  }
  let (from_line0, from_node) = if from_index <= 0 {
    (line_no_(display.view[0].line), display.view[0].node)
  } else {
    (
      line_no_(display.view[from_index].line),
      display.view[from_index - 1].node.unwrap().next_sibling(),
    )
  }
  let to_index = find_view_index(cm, to.line)
  let (to_line0, to_node) = if to_index == display.view.length() - 1 {
    (display.view_to - 1, display.line_div.last_child())
  } else {
    (
      line_no_(display.view[to_index + 1].line) - 1,
      display.view[to_index + 1].node.unwrap().previous_sibling(),
    )
  }
  guard from_node is Some(from_node) else { return false }
  let mut from_line = from_line0
  let mut to_line = to_line0
  let new_text = cm.doc.split_lines(
    dom_text_between(cm, from_node, to_node, from_line, to_line),
  )
  let old_text = get_between(
    cm.doc,
    Pos::new(from_line, 0),
    Pos::new(to_line, get_line(cm.doc, to_line).text.length()),
  )
  while new_text.length() > 1 && old_text.length() > 1 {
    if lst(new_text) == lst(old_text) {
      new_text.pop() |> ignore
      old_text.pop() |> ignore
      to_line -= 1
    } else if new_text[0] == old_text[0] {
      new_text.remove(0) |> ignore
      old_text.remove(0) |> ignore
      from_line += 1
    } else {
      break
    }
  }
  let mut cut_front = 0
  let mut cut_end = 0
  let new_top = new_text[0]
  let old_top = old_text[0]
  let max_cut_front = imin(new_top.length(), old_top.length())
  while cut_front < max_cut_front &&
        code_at(new_top, cut_front) == code_at(old_top, cut_front) {
    cut_front += 1
  }
  let new_bot = lst(new_text)
  let old_bot = lst(old_text)
  let max_cut_end = imin(
    new_bot.length() - (if new_text.length() == 1 { cut_front } else { 0 }),
    old_bot.length() - (if old_text.length() == 1 { cut_front } else { 0 }),
  )
  while cut_end < max_cut_end &&
        code_at(new_bot, new_bot.length() - cut_end - 1) ==
        code_at(old_bot, old_bot.length() - cut_end - 1) {
    cut_end += 1
  }
  // Try to move start of change to start of selection if ambiguous
  if new_text.length() == 1 && old_text.length() == 1 && from_line == from.line {
    while cut_front != 0 &&
          cut_front > from.ch &&
          code_at(new_bot, new_bot.length() - cut_end - 1) ==
          code_at(old_bot, old_bot.length() - cut_end - 1) {
      cut_front -= 1
      cut_end += 1
    }
  }
  new_text[new_text.length() - 1] = zwsp_start_re.replace(
    slice(new_bot, 0, end=new_bot.length() - cut_end),
    "",
  )
  new_text[0] = zwsp_end_re.replace(slice(new_text[0], cut_front), "")
  let ch_from = Pos::new(from_line, cut_front)
  let ch_to = Pos::new(
    to_line,
    if old_text.length() > 0 {
      lst(old_text).length() - cut_end
    } else {
      0
    },
  )
  if new_text.length() > 1 || new_text[0] != "" || cmp(ch_from, ch_to) != 0 {
    replace_range_inner(cm.doc, new_text, ch_from, ch_to, Some("+input"))
    return true
  }
  false
}

///|
impl InputStyle for ContentEditableInput with fn ensure_polled(self) {
  // Flush a pending DOM read, so that commands see the typed text.
  if self.read_dom_timeout is Some(t) && self.composing is None {
    @js.clear_timeout(t)
    self.read_dom_timeout = None
    self.update_from_dom()
  }
  self.force_composition_end()
}

///|
impl InputStyle for ContentEditableInput with fn reset(self, _) {
  self.force_composition_end()
}

///|
fn ContentEditableInput::force_composition_end(
  self : ContentEditableInput,
) -> Unit {
  if self.composing is None {
    return
  }
  match self.read_dom_timeout {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  self.composing = None
  self.update_from_dom()
  self.d().blur()
  self.d().focus()
}

///|
fn ContentEditableInput::read_from_dom_soon(
  self : ContentEditableInput,
) -> Unit {
  if self.read_dom_timeout is Some(_) {
    return
  }
  self.read_dom_timeout = Some(
    @js.set_timeout(
      () => {
        self.read_dom_timeout = None
        match self.composing {
          Some(c) => if c.done { self.composing = None } else { return }
          None => ()
        }
        self.update_from_dom()
      },
      80,
    ),
  )
}

///|
fn ContentEditableInput::update_from_dom(self : ContentEditableInput) -> Unit {
  if self.cm.is_read_only() || !self.poll_content() {
    run_in_op(self.cm, () => reg_change(self.cm))
  }
}

///|
impl InputStyle for ContentEditableInput with fn update_from_dom(self) {
  self.update_from_dom()
}

///|
impl InputStyle for ContentEditableInput with fn set_uneditable(_, node) {
  node.set_content_editable("false")
}

///|
impl InputStyle for ContentEditableInput with fn on_key_press(self, e) {
  if e.raw_char_code() == 0 || self.composing is Some(_) {
    return
  }
  e.prevent_default()
  if !self.cm.is_read_only() {
    run_in_op(self.cm, () => {
      apply_text_input(self.cm, @js.str_from_code(e.char_code()), 0, None, None)
    })
  }
}

///|
impl InputStyle for ContentEditableInput with fn read_only_changed(self, val) {
  self
  .d()
  .set_content_editable(if val != "nocursor" { "true" } else { "false" })
}

///|
impl InputStyle for ContentEditableInput with fn on_context_menu(_, _) {

}

///|
impl InputStyle for ContentEditableInput with fn reset_position(_) {

}

///|
impl InputStyle for ContentEditableInput with fn slow_poll(_) {

}

///|
impl InputStyle for ContentEditableInput with fn fast_poll(_) {

}

///|
impl InputStyle for ContentEditableInput with fn poll(_) {
  false
}

///|
impl InputStyle for ContentEditableInput with fn needs_content_attribute(_) {
  true
}

///|
fn pos_to_dom(cm : Editor, pos : Pos) -> (@js.Node, Int32)? {
  guard find_view_for_line(cm, pos.line) is Some(view) else { return None }
  if view.hidden {
    return None
  }
  let line = get_line(cm.doc, pos.line)
  let info = map_from_line_view(view, line, pos.line)
  let side = match get_order(line, cm.doc.direction) {
    Parts(order) => {
      let part_pos = @model.get_bidi_part_at(order, pos.ch, None).unwrap_or(0)
      if part_pos % 2 != 0 {
        "right"
      } else {
        "left"
      }
    }
    _ => "left"
  }
  let result = node_and_offset_in_line_map(info.map, pos.ch, Some(side))
  Some(
    (
      result.node,
      if result.collapse == Some("right") {
        result.end
      } else {
        result.start
      },
    ),
  )
}

///|
fn is_in_gutter(node : @js.Node?) -> Bool {
  let mut scan = node
  while scan is Some(n) {
    if index_of(n.class_name(), "CodeMirror-gutter-wrapper") >= 0 {
      return true
    }
    scan = n.parent_node()
  }
  false
}

///|
let block_re : @js.RegExp = @js.RegExp::new(
  "^(pre|div|p|li|table|br)$",
  flags="i",
)

///|
let br_re : @js.RegExp = @js.RegExp::new("^br$", flags="i")

///|
let pre_p_re : @js.RegExp = @js.RegExp::new("^(pre|p)$", flags="i")

///|
let zwsp_g_re : @js.RegExp = @js.RegExp::new("\\u200b", flags="g")

///|
let nbsp_g_re : @js.RegExp = @js.RegExp::new("\\u00a0", flags="g")

///|
fn dom_text_between(
  cm : Editor,
  from : @js.Node,
  to : @js.Node?,
  from_line : Int32,
  to_line : Int32,
) -> String {
  let text = StringBuilder()
  let mut closing = false
  let line_sep = cm.doc.line_separator()
  let mut extra_linebreak = false
  let close = () => {
    if closing {
      text.write_string(line_sep)
      if extra_linebreak {
        text.write_string(line_sep)
      }
      closing = false
      extra_linebreak = false
    }
  }
  let add_text = (s : String) => {
    if s != "" {
      close()
      text.write_string(s)
    }
  }
  fn walk(node : @js.Node) -> Unit {
    if node.node_type() == 1 {
      match node.get_attribute("cm-text") {
        Some(t) if t != "" => {
          add_text(t)
          return
        }
        _ => ()
      }
      match node.get_attribute("cm-marker") {
        Some(id) => {
          let id = @js.parse_int(id, 10).to_int()
          let found = cm.doc.find_marks(
            Pos::new(from_line, 0),
            Pos::new(to_line + 1, 0),
            filter=m => m.id == id,
          )
          if found.length() > 0 {
            match found[0].find_range() {
              Some((f, t)) => add_text(get_between(cm.doc, f, t).join(line_sep))
              None => ()
            }
          }
          return
        }
        None => ()
      }
      if node.get_attribute("contenteditable") == Some("false") {
        return
      }
      let is_block = block_re.matches(node.node_name())
      if !br_re.matches(node.node_name()) && node.text_content().length() == 0 {
        return
      }
      if is_block {
        close()
      }
      for i in 0..<node.child_count() {
        walk(node.child_at(i))
      }
      if pre_p_re.matches(node.node_name()) {
        extra_linebreak = true
      }
      if is_block {
        closing = true
      }
    } else if node.node_type() == 3 {
      add_text(nbsp_g_re.replace(zwsp_g_re.replace(node.node_value(), ""), " "))
    }
  }

  let mut from = Some(from)
  while from is Some(f) {
    walk(f)
    match to {
      Some(t) => if f == t { break }
      None => ()
    }
    from = f.next_sibling()
    extra_linebreak = false
  }
  text.to_string()
}

///|
/// Map a DOM position to a document position. The flag is true when the
/// position is uncertain ("bad").
fn dom_to_pos(cm : Editor, node : @js.Node?, offset : Int32) -> (Pos, Bool)? {
  guard node is Some(node) else { return None }
  let mut node : @js.Node? = Some(node)
  let mut offset = offset
  let mut line_node = node.unwrap()
  if line_node == cm.display.line_div {
    if offset >= cm.display.line_div.child_count() {
      return Some(
        (clip_pos(cm.doc, line_end_pos(cm.doc, cm.display.view_to - 1)), true),
      )
    }
    line_node = cm.display.line_div.child_at(offset)
    node = None
    offset = 0
  } else {
    while true {
      if line_node == cm.display.line_div {
        return None
      }
      match line_node.parent_node() {
        Some(p) => {
          if p == cm.display.line_div {
            break
          }
          line_node = p
        }
        None => return None
      }
    }
  }
  for lv in cm.display.view {
    match lv.node {
      Some(n) =>
        if n == line_node {
          return locate_node_in_line_view(lv, node, offset)
        }
      None => ()
    }
  }
  None
}

///|
fn locate_node_in_line_view(
  line_view : LineView,
  node : @js.Node?,
  offset : Int32,
) -> (Pos, Bool)? {
  let wrapper = line_view.text.unwrap().first_child().unwrap()
  let mut bad = false
  guard node is Some(node) && contains(wrapper, node) else {
    return Some((Pos::new(line_no_(line_view.line), 0), true))
  }
  let mut node = node
  let mut offset = offset
  if node == wrapper {
    bad = true
    if offset >= wrapper.child_count() {
      let line = match line_view.rest {
        Some(r) => lst(r)
        None => line_view.line
      }
      return Some((Pos::new(line_no_(line), line.text.length()), bad))
    }
    node = wrapper.child_at(offset)
    offset = 0
  }
  let mut text_node : @js.Node? = if node.node_type() == 3 {
    Some(node)
  } else {
    None
  }
  let mut top_node = node
  if text_node is None &&
    node.child_count() == 1 &&
    node.first_child().unwrap().node_type() == 3 {
    let tn = node.first_child().unwrap()
    text_node = Some(tn)
    if offset != 0 {
      offset = tn.node_value().length()
    }
  }
  while true {
    match top_node.parent_node() {
      Some(p) => if p == wrapper { break } else { top_node = p }
      None => break
    }
  }
  let measure = line_view.measure.unwrap()
  let maps = measure.maps
  let find = (text_node : @js.Node?, top_node : @js.Node?, offset : Int32) => {
    for i in -1..<maps.length() {
      let map = if i < 0 { measure.map } else { maps[i] }
      for item in map {
        let cur_node = item.node
        if opt_node_eq(Some(cur_node), text_node) ||
          opt_node_eq(Some(cur_node), top_node) {
          let line = line_no_(
            if i < 0 {
              line_view.line
            } else {
              line_view.rest.unwrap()[i]
            },
          )
          let mut ch = item.start + offset
          if offset < 0 || !opt_node_eq(Some(cur_node), text_node) {
            ch = if offset != 0 { item.end } else { item.start }
          }
          return Some(Pos::new(line, ch))
        }
      }
    }
    None
  }
  match find(text_node, Some(top_node), offset) {
    Some(found) => return Some((found, bad))
    None => ()
  }
  // FIXME this is all really shaky. might handle the few cases it needs to
  // handle, but likely to cause problems
  let mut after = top_node.next_sibling()
  let mut dist = match text_node {
    Some(t) => t.node_value().length() - offset
    None => 0
  }
  while after is Some(a) {
    match find(Some(a), a.first_child(), 0) {
      Some(found) => return Some((Pos::new(found.line, found.ch - dist), bad))
      None => dist += a.text_content().length()
    }
    after = a.next_sibling()
  }
  let mut before = top_node.previous_sibling()
  let mut dist = offset
  while before is Some(b) {
    match find(Some(b), b.first_child(), -1) {
      Some(found) => return Some((Pos::new(found.line, found.ch + dist), bad))
      None => dist += b.text_content().length()
    }
    before = b.previous_sibling()
  }
  None
}
