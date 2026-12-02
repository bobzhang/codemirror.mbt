// TEXTAREA INPUT STYLE

///|
priv struct TextareaInput {
  cm : Editor
  mut prev_input : String
  mut polling_fast : Bool
  polling : Delayed
  mut composing : Composing?
  mut resetting : Bool
  mut wrapper : @js.Node?
  mut textarea : @js.Node?
  mut context_menu_pending : (() -> Unit)?
}

///|
fn TextareaInput::new(cm : Editor) -> TextareaInput {
  {
    cm,
    prev_input: "",
    polling_fast: false,
    polling: Delayed::new(),
    composing: None,
    resetting: false,
    wrapper: None,
    textarea: None,
    context_menu_pending: None,
  }
}

///|
fn TextareaInput::te(self : TextareaInput) -> @js.Node {
  self.textarea.unwrap()
}

///|
fn TextareaInput::prepare_copy_cut(self : TextareaInput, e : @js.Event) -> Unit {
  let cm = self.cm
  if signal_dom_event(cm, e) {
    return
  }
  if cm.doc.something_selected() {
    set_last_copied(false, cm.doc.get_selections())
  } else if !cm.options.line_wise_copy_cut {
    return
  } else {
    let (text, ranges) = @model.copyable_ranges(cm.doc)
    set_last_copied(true, text)
    if e.type_() == "cut" {
      cm.doc.set_selections(ranges, scroll=false)
    } else {
      self.prev_input = ""
      self.te().set_value(text.join("\n"))
      select_input(self.te())
    }
  }
  if e.type_() == "cut" {
    cm.state.cut_incoming = @js.now()
  }
}

///|
extern "js" fn dispatch_paste(te : @js.Node, e : @js.Event) -> Unit =
  #|(te, e) => {
  #|  const event = new Event("paste")
  #|  event.clipboardData = e.clipboardData
  #|  te.dispatchEvent(event)
  #|}

///|
impl InputStyle for TextareaInput with fn init(self, display) {
  let cm = self.cm
  // Wraps and hides input textarea
  let wrapper = hidden_textarea()
  self.wrapper = Some(wrapper)
  // The semihidden textarea that is focused when the editor is focused,
  // and receives input.
  let te = wrapper.first_child().unwrap()
  self.textarea = Some(te)
  let opts = cm.options
  disable_browser_magic(
    te,
    opts.spellcheck,
    opts.autocorrect,
    opts.autocapitalize,
  )
  match display.wrapper.first_child() {
    Some(fc) => ignore(display.wrapper.insert_before(wrapper, fc))
    None => ignore(display.wrapper.append_child(wrapper))
  }
  // Needed to hide big blue blinking cursor on Mobile Safari
  if ios {
    te.set_style("width", "0px")
  }
  te.add_event_listener("input", _ => ignore(InputStyle::poll(self)))
  te.add_event_listener("paste", e => {
    if signal_dom_event(cm, e) || handle_paste(e, cm) {
      return
    }
    cm.state.paste_incoming = @js.now()
    InputStyle::fast_poll(self)
  })
  te.add_event_listener("cut", e => self.prepare_copy_cut(e))
  te.add_event_listener("copy", e => self.prepare_copy_cut(e))
  display.scroller.add_event_listener("paste", e => {
    if event_in_widget(display, e) || signal_dom_event(cm, e) {
      return
    }
    // Pass the `paste` event to the textarea so it's handled by its event
    // listener.
    dispatch_paste(te, e)
  })
  // Prevent normal selection in the editor (we handle our own)
  display.line_space.add_event_listener("selectstart", e => {
    if !event_in_widget(display, e) {
      e.prevent_default()
    }
  })
  te.add_event_listener("compositionstart", _ => {
    let start = cm.doc.get_cursor(which="from")
    match self.composing {
      Some(c) => c.range.clear()
      None => ()
    }
    self.composing = Some({
      start,
      range: cm.doc.mark_text(
        start,
        cm.doc.get_cursor(which="to"),
        options=MarkOptions::new(class_name="CodeMirror-composing"),
      ),
    })
  })
  te.add_event_listener("compositionend", _ => {
    match self.composing {
      Some(c) => {
        ignore(InputStyle::poll(self))
        c.range.clear()
        self.composing = None
      }
      None => ()
    }
  })
}

///|
impl InputStyle for TextareaInput with fn screen_reader_label_changed(
  self,
  label,
) {
  match label {
    Some(l) => self.te().set_attribute("aria-label", l)
    None => self.te().remove_attribute("aria-label")
  }
}

///|
impl InputStyle for TextareaInput with fn prepare_selection(self) {
  // Redraw the selection and/or cursor
  let cm = self.cm
  let display = cm.display
  let doc = cm.doc
  let result = prepare_selection_default(cm)
  // Move the hidden textarea near the cursor to prevent scrolling artifacts
  if cm.options.move_input_with_cursor {
    let head_pos = cursor_coords(cm, doc.sel.primary().head, "div")
    let wrap_off = display.wrapper.get_bounding_client_rect()
    let line_off = display.line_div.get_bounding_client_rect()
    result.te_top = Some(
      dmax(
        0.0,
        dmin(
          display.wrapper.client_height() - 10.0,
          head_pos.top + line_off.top() - wrap_off.top(),
        ),
      ),
    )
    result.te_left = Some(
      dmax(
        0.0,
        dmin(
          display.wrapper.client_width() - 10.0,
          head_pos.left + line_off.left() - wrap_off.left(),
        ),
      ),
    )
  }
  result
}

///|
impl InputStyle for TextareaInput with fn show_selection(
  self,
  drawn,
  _take_focus,
) {
  let cm = self.cm
  let display = cm.display
  ignore(remove_children_and_add(display.cursor_div, drawn.cursors))
  ignore(remove_children_and_add(display.selection_div, drawn.selection))
  match (drawn.te_top, drawn.te_left) {
    (Some(t), Some(l)) => {
      self.wrapper.unwrap().set_style("top", px(t))
      self.wrapper.unwrap().set_style("left", px(l))
    }
    _ => ()
  }
}

///|
/// Reset the input to correspond to the selection (or to be empty, when
/// not typing and nothing is selected).
impl InputStyle for TextareaInput with fn reset(self, typing) {
  if self.context_menu_pending is Some(_) ||
    (self.composing is Some(_) && typing) {
    return
  }
  let cm = self.cm
  self.resetting = true
  if cm.doc.something_selected() {
    self.prev_input = ""
    let content = cm.doc.get_selection()
    self.te().set_value(content)
    if cm.state.focused {
      select_input(self.te())
    }
  } else if !typing {
    self.prev_input = ""
    self.te().set_value("")
  }
  self.resetting = false
}

///|
impl InputStyle for TextareaInput with fn get_field(self) {
  self.te()
}

///|
impl InputStyle for TextareaInput with fn supports_touch(_) {
  false
}

///|
impl InputStyle for TextareaInput with fn focus(self) {
  if self.cm.options.read_only != "nocursor" &&
    (
      !mobile ||
      !(match active_elt(self.te().root_node()) {
        Some(a) => a == self.te()
        None => false
      })
    ) {
    ignore(@js.try_js(() => self.te().focus()))
  }
}

///|
impl InputStyle for TextareaInput with fn blur(self) {
  self.te().blur()
}

///|
impl InputStyle for TextareaInput with fn reset_position(self) {
  self.wrapper.unwrap().set_style("top", "0px")
  self.wrapper.unwrap().set_style("left", "0px")
}

///|
impl InputStyle for TextareaInput with fn received_focus(self) {
  InputStyle::slow_poll(self)
}

///|
/// Poll for input changes, using the normal rate of polling. This runs as
/// long as the editor is focused.
impl InputStyle for TextareaInput with fn slow_poll(self) {
  if self.polling_fast {
    return
  }
  self.polling.set(self.cm.options.poll_interval, () => {
    ignore(InputStyle::poll(self))
    if self.cm.state.focused {
      InputStyle::slow_poll(self)
    }
  })
}

///|
/// When an event has just come in that is likely to add or change
/// something in the input textarea, we poll faster, to ensure that the
/// change appears on the screen quickly.
impl InputStyle for TextareaInput with fn fast_poll(self) {
  let mut missed = false
  self.polling_fast = true
  fn p() -> Unit {
    let changed = InputStyle::poll(self)
    if !changed && !missed {
      missed = true
      self.polling.set(60, p)
    } else {
      self.polling_fast = false
      InputStyle::slow_poll(self)
    }
  }

  self.polling.set(20, p)
}

///|
let private_area_re : @js.RegExp = @js.RegExp::new("[\\uf700-\\uf7ff]")

///|
/// Read input from the textarea, and update the document to match.
impl InputStyle for TextareaInput with fn poll(self) {
  let cm = self.cm
  let input = self.te()
  let mut prev_input = self.prev_input
  // Since this is called a *lot*, try to bail out as cheaply as possible
  // when it is clear that nothing happened.
  if self.context_menu_pending is Some(_) ||
    self.resetting ||
    !cm.state.focused ||
    (input.has_selection() && prev_input == "" && self.composing is None) ||
    cm.is_read_only() ||
    cm.options.disable_input ||
    cm.state.key_seq.val is Some(_) {
    return false
  }
  let text = input.value()
  // If nothing changed, bail.
  if text == prev_input && !cm.doc.something_selected() {
    return false
  }
  // Work around inexplicable appearance of private area unicode characters
  // on some key combos in Mac (#2689).
  if mac && private_area_re.matches(text) {
    cm.display.input.reset(false)
    return false
  }
  match cm.display.sel_for_context_menu {
    Some(s) =>
      if physical_equal(cm.doc.sel, s) {
        let first = code_at(text, 0)
        if first == 0x200b && prev_input == "" {
          prev_input = "\u{200b}"
        }
        if first == 0x21da {
          InputStyle::reset(self, false)
          cm.run_command("undo")
          return false
        }
      }
    None => ()
  }
  // Find the part of the input that is actually new
  let mut same = 0
  let l = imin(prev_input.length(), text.length())
  while same < l && code_at(prev_input, same) == code_at(text, same) {
    same += 1
  }
  run_in_op(cm, () => {
    apply_text_input(
      cm,
      slice(text, same),
      prev_input.length() - same,
      None,
      if self.composing is Some(_) {
        Some("*compose")
      } else {
        None
      },
    )
    // Don't leave long text in the textarea, since it makes further polling
    // slow
    if text.length() > 1000 || index_of(text, "\n") > -1 {
      input.set_value("")
      self.prev_input = ""
    } else {
      self.prev_input = text
    }
    match self.composing {
      Some(c) => {
        c.range.clear()
        c.range = cm.doc.mark_text(
          c.start,
          cm.doc.get_cursor(which="to"),
          options=MarkOptions::new(class_name="CodeMirror-composing"),
        )
      }
      None => ()
    }
  })
  true
}

///|
impl InputStyle for TextareaInput with fn ensure_polled(self) {
  if self.polling_fast && InputStyle::poll(self) {
    self.polling_fast = false
  }
}

///|
impl InputStyle for TextareaInput with fn on_key_press(self, _) {
  InputStyle::fast_poll(self)
}

///|
impl InputStyle for TextareaInput with fn on_context_menu(self, e) {
  let input = self
  let cm = input.cm
  let display = cm.display
  let te = input.te()
  match input.context_menu_pending {
    Some(f) => f()
    None => ()
  }
  guard pos_from_mouse(cm, e) is Some(pos) else { return }
  if presto {
    return
  }
  // Reset the current text selection only if the click is done outside of
  // the selection and 'resetSelectionOnContextMenu' option is true.
  let reset = cm.options.reset_selection_on_context_menu
  if reset && cm.doc.sel.contains(pos) == -1 {
    run_in_op(cm, () => {
      set_selection(cm.doc, simple_selection(pos), scroll=false)
    })
  }
  let old_css = te.get_css_text()
  let wrapper = input.wrapper.unwrap()
  let old_wrapper_css = wrapper.get_css_text()
  let wrapper_box = offset_parent_rect_raw(wrapper)
  wrapper.set_css_text("position: static")
  te.set_css_text(
    "position: absolute; width: 30px; height: 30px; top: " +
    px(e.client_y() - wrapper_box.top() - 5.0) +
    "; left: " +
    px(e.client_x() - wrapper_box.left() - 5.0) +
    "; z-index: 1000; background: transparent; outline: none; border-width: 0; outline: none; overflow: hidden; opacity: .05; filter: alpha(opacity=5);",
  )
  let old_scroll_y = if webkit { scroll_y(te) } else { 0.0 }
  display.input.focus()
  if webkit {
    scroll_to_y(te, old_scroll_y)
  }
  display.input.reset(false)
  // Adds "Select all" to context menu in FF
  if !cm.doc.something_selected() {
    te.set_value(" ")
    input.prev_input = " "
  }
  display.sel_for_context_menu = Some(cm.doc.sel)
  @js.clear_timeout(display.detecting_select_all)

  // Select-all will be greyed out if there's nothing to select, so this
  // adds a zero-width space so that we can later check whether it got
  // selected.
  let prepare_select_all_hack = () => {
    let selected = cm.doc.something_selected()
    let extval = "\u{200b}" + (if selected { te.value() } else { "" })
    te.set_value("\u{21da}") // Used to catch context-menu undo
    te.set_value(extval)
    input.prev_input = if selected { "" } else { "\u{200b}" }
    te.set_selection_start(1)
    te.set_selection_end(extval.length())
    // Re-set this, in case some other handler touched the selection in the
    // meantime.
    display.sel_for_context_menu = Some(cm.doc.sel)
  }
  let rehide_ref : Ref[() -> Unit] = { val: () => (), }
  let rehide = () => {
    guard input.context_menu_pending is Some(f) else { return }
    if !physical_equal(f, rehide_ref.val) {
      return
    }
    input.context_menu_pending = None
    wrapper.set_css_text(old_wrapper_css)
    te.set_css_text(old_css)
    // Try to detect the user choosing select-all
    prepare_select_all_hack()
    let mut i = 0
    fn poll() -> Unit {
      let same_sel = match display.sel_for_context_menu {
        Some(s) => physical_equal(s, cm.doc.sel)
        None => false
      }
      if same_sel &&
        te.selection_start() == 0 &&
        te.selection_end() > 0 &&
        input.prev_input == "\u{200b}" {
        run_in_op(cm, () => select_all(cm))
      } else if i < 10 {
        i += 1
        display.detecting_select_all = @js.set_timeout(poll, 500)
      } else {
        display.sel_for_context_menu = None
        display.input.reset(false)
      }
    }

    display.detecting_select_all = @js.set_timeout(poll, 200)
  }
  rehide_ref.val = rehide
  input.context_menu_pending = Some(rehide)
  if capture_right_click {
    e.stop()
    let w = @js.window()
    let mouseup_ref : Ref[(@js.Event) -> Unit] = { val: _ => (), }
    let mouseup = (_ : @js.Event) => {
      w.remove_event_listener("mouseup", mouseup_ref.val)
      ignore(@js.set_timeout(rehide, 20))
    }
    mouseup_ref.val = mouseup
    w.add_event_listener("mouseup", mouseup)
  } else {
    ignore(@js.set_timeout(rehide, 50))
  }
}

///|
impl InputStyle for TextareaInput with fn read_only_changed(self, val) {
  if val == "false" {
    InputStyle::reset(self, false)
  }
  self.te().set_bool_prop("disabled", val == "nocursor")
  self.te().set_bool_prop("readOnly", val != "false")
}

///|
impl InputStyle for TextareaInput with fn set_uneditable(_, _) {

}

///|
impl InputStyle for TextareaInput with fn needs_content_attribute(_) {
  false
}

///|
impl InputStyle for TextareaInput with fn show_primary_selection(_) {

}

///|
extern "js" fn offset_parent_rect_raw(n : @js.Node) -> @js.Rect = "(n) => (n.offsetParent || n.ownerDocument.body).getBoundingClientRect()"

///|
extern "js" fn scroll_y(n : @js.Node) -> Double = "(n) => n.ownerDocument.defaultView.scrollY"

///|
extern "js" fn scroll_to_y(n : @js.Node, y : Double) -> Unit = "(n, y) => n.ownerDocument.defaultView.scrollTo(null, y)"
