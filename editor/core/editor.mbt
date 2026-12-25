// A CodeMirror instance represents an editor.

///|
priv struct NullInput {}

///|
impl InputStyle for NullInput with fn init(_, _) {

}

///|
impl InputStyle for NullInput with fn prepare_selection(_) {
  abort("input not initialized")
}

///|
impl InputStyle for NullInput with fn show_selection(_, _, _) {

}

///|
impl InputStyle for NullInput with fn reset(_, _) {

}

///|
impl InputStyle for NullInput with fn get_field(_) {
  abort("input not initialized")
}

///|
impl InputStyle for NullInput with fn supports_touch(_) {
  false
}

///|
impl InputStyle for NullInput with fn focus(_) {

}

///|
impl InputStyle for NullInput with fn blur(_) {

}

///|
impl InputStyle for NullInput with fn reset_position(_) {

}

///|
impl InputStyle for NullInput with fn received_focus(_) {

}

///|
impl InputStyle for NullInput with fn slow_poll(_) {

}

///|
impl InputStyle for NullInput with fn fast_poll(_) {

}

///|
impl InputStyle for NullInput with fn ensure_polled(_) {

}

///|
impl InputStyle for NullInput with fn poll(_) {
  false
}

///|
impl InputStyle for NullInput with fn on_key_press(_, _) {

}

///|
impl InputStyle for NullInput with fn on_context_menu(_, _) {

}

///|
impl InputStyle for NullInput with fn read_only_changed(_, _) {

}

///|
impl InputStyle for NullInput with fn screen_reader_label_changed(_, _) {

}

///|
impl InputStyle for NullInput with fn set_uneditable(_, _) {

}

///|
impl InputStyle for NullInput with fn needs_content_attribute(_) {
  false
}

///|
impl InputStyle for NullInput with fn show_primary_selection(_) {

}

///|
/// An input style factory, for the `inputStyle` option.
pub type InputStyleFactory = (Editor) -> &InputStyle

///|
let input_styles : Map[String, InputStyleFactory] = Map([])

///|
pub fn define_input_style(name : String, f : InputStyleFactory) -> Unit {
  input_styles[name] = f
}

///|
/// The display handles the DOM integration, both for input reading and
/// content drawing.
fn Display::new(
  place : ((@js.Node) -> Unit)?,
  doc : Doc,
  options : Options,
) -> Display {
  // Covers bottom-right square when both scrollbars are present.
  let scrollbar_filler = elt("div", class_name="CodeMirror-scrollbar-filler")
  scrollbar_filler.set_attribute("cm-not-content", "true")
  // Covers bottom of gutter when coverGutterNextToScrollbar is on and h
  // scrollbar is present.
  let gutter_filler = elt("div", class_name="CodeMirror-gutter-filler")
  gutter_filler.set_attribute("cm-not-content", "true")
  // Will contain the actual code, positioned to cover the viewport.
  let line_div = elt_p("div", class_name="CodeMirror-code")
  // Elements are added to these to represent selection and cursors.
  let selection_div = elt("div", style="position: relative; z-index: 1")
  let cursor_div = elt("div", class_name="CodeMirror-cursors")
  // A visibility: hidden element used to find the size of things.
  let measure = elt("div", class_name="CodeMirror-measure")
  // When lines outside of the viewport are measured, they are drawn in this.
  let line_measure = elt("div", class_name="CodeMirror-measure")
  // Wraps everything that needs to exist inside the vertically-padded
  // coordinate system
  let line_space = elt_p(
    "div",
    children=[measure, line_measure, selection_div, cursor_div, line_div],
    style="position: relative; outline: none",
  )
  let lines = elt_p("div", children=[line_space], class_name="CodeMirror-lines")
  // Moved around its parent to cover visible view.
  let mover = elt("div", children=[lines], style="position: relative")
  // Set to the height of the document, allowing scrolling.
  let sizer = elt("div", children=[mover], class_name="CodeMirror-sizer")
  // Behavior of elts with overflow: auto and padding is inconsistent
  // across browsers. This is used to ensure the scrollable area is big
  // enough.
  let height_forcer = elt(
    "div",
    style="position: absolute; height: " + px(scroller_gap) + "; width: 1px;",
  )
  // Will contain the gutters, if any.
  let gutters = elt("div", class_name="CodeMirror-gutters")
  // Actual scrollable element.
  let scroller = elt(
    "div",
    children=[sizer, height_forcer, gutters],
    class_name="CodeMirror-scroll",
  )
  scroller.set_attribute("tabIndex", "-1")
  // The element in which the editor lives.
  let wrapper = elt(
    "div",
    children=[scrollbar_filler, gutter_filler, scroller],
    class_name="CodeMirror",
  )
  // This attribute is respected by automatic translation systems such as
  // Google Translate.
  wrapper.set_attribute("translate", "no")
  if !webkit && !(gecko && mobile) {
    scroller.set_draggable(true)
  }
  match place {
    Some(p) => p(wrapper)
    None => ()
  }
  let d : Display = {
    input: NullInput::{ },
    scrollbar_filler,
    gutter_filler,
    line_div,
    selection_div,
    cursor_div,
    measure,
    line_measure,
    line_space,
    mover,
    sizer,
    sizer_width: None,
    height_forcer,
    gutters,
    line_gutter: None,
    scroller,
    wrapper,
    // Current rendered range (may be bigger than the view window).
    view_from: doc.first,
    view_to: doc.first,
    reported_view_from: doc.first,
    reported_view_to: doc.first,
    // Information about the rendered lines.
    view: [],
    rendered_view: None,
    external_measured: None,
    view_offset: 0.0,
    last_wrap_height: 0.0,
    last_wrap_width: 0.0,
    update_line_numbers: None,
    native_bar_width: 0.0,
    bar_height: 0.0,
    bar_width: 0.0,
    scrollbars_clipped: false,
    line_num_width: 0.0,
    line_num_inner_width: 0.0,
    line_num_chars: None,
    align_widgets: false,
    cached_char_width: None,
    cached_text_height: None,
    cached_padding_h: None,
    max_line: None,
    max_line_length: 0,
    max_line_changed: false,
    wheel_dx: 0.0,
    wheel_dy: 0.0,
    wheel_start_x: None,
    wheel_start_y: 0.0,
    shift: false,
    sel_for_context_menu: None,
    active_touch: None,
    gutter_specs: get_gutters(options.gutters, options.line_numbers),
    scrollbars: None,
    blinker: 0,
    drag_functions: None,
    current_wheel_target: None,
    detecting_select_all: 0,
    drag_cursor: None,
    emitter: Emitter::new(),
  }
  render_gutters(d)
  d
}

///|
let next_editor_id : Ref[Int32] = { val: 0, }

///|
let core_initialized : Ref[Bool] = { val: false, }

///|
/// Register the built-in commands, keymaps and input styles (idempotent).
pub fn ensure_core_initialized() -> Unit {
  if core_initialized.val {
    return
  }
  core_initialized.val = true
  init_default_keymaps()
  install_builtin_commands(commands)
  define_input_style("textarea", cm => TextareaInput::new(cm))
  define_input_style("contenteditable", cm => ContentEditableInput::new(cm))
}

///|
/// Create an editor. `place` receives the wrapper element to insert into
/// the document. `config` is a JSON object of options (as in CodeMirror),
/// and `setup` can adjust the typed options before the editor is built.
#alias(new, pending_deprecated="Use `Editor(...)` instead")
pub fn Editor::Editor(
  place : ((@js.Node) -> Unit)?,
  config~ : Json = Json::object(Map([])),
  doc? : Doc,
  setup? : (Options) -> Unit,
) -> Editor {
  ensure_core_initialized()
  let options = Options::default()
  match config {
    Object(o) =>
      for k, v in o {
        options.store(k, v)
      }
    _ => ()
  }
  for name, e in ext_options {
    if !options.extra.contains(name) {
      options.extra[name] = e.default
    }
  }
  match setup {
    Some(f) => f(options)
    None => ()
  }
  let doc = match doc {
    Some(d) => {
      if config is Object(o) && o.contains("mode") {
        d.set_mode_option(options.mode)
      }
      d
    }
    None =>
      Doc::new(
        options.value,
        mode=options.mode,
        line_sep?=options.line_separator,
        direction=options.direction,
      )
  }
  let display = Display::new(place, doc, options)
  next_editor_id.val += 1
  let cm : Editor = {
    id: next_editor_id.val,
    options,
    doc,
    display,
    state: {
      key_maps: [],
      overlays: [],
      mode_gen: 0,
      overwrite: false,
      delaying_blur_event: false,
      focused: false,
      suppress_edits: false,
      paste_incoming: -1.0,
      cut_incoming: -1.0,
      selecting_text: None,
      dragging_text: None,
      highlight: Delayed::new(),
      key_seq: { val: None, },
      special_chars: options.special_chars,
      last_middle_down: 0.0,
      composing: false,
      ext: Map([]),
    },
    cur_op: None,
    emitter: Emitter::new(),
  }
  let factory = match input_styles.get(options.input_style) {
    Some(f) => f
    None => input_styles["textarea"]
  }
  let input = factory(cm)
  display.input = input
  input.init(display)
  set_wrapper_editor(display.wrapper, cm)
  theme_changed(cm)
  if options.line_wrapping {
    display.wrapper.set_class_name(
      display.wrapper.class_name() + " CodeMirror-wrap",
    )
  }
  init_scrollbars(cm)
  if options.autofocus && !mobile {
    display.input.focus()
  }
  register_event_handlers(cm)
  ensure_global_handlers()
  live_editors.push(cm)
  start_operation(cm)
  @js.try_finally(
    () => {
      cm.cur_op.unwrap().force_update = true
      attach_doc(cm, doc)
      if (options.autofocus && !mobile) || cm.has_focus() {
        ignore(
          @js.set_timeout(
            () => if cm.has_focus() && !cm.state.focused { on_focus(cm, None) },
            20,
          ),
        )
      } else {
        on_blur(cm, None)
      }
      for name in core_option_names {
        run_option_handler(cm, name, cm.get_option(name), None)
      }
      for name, _ in ext_options {
        run_option_handler(cm, name, cm.get_option(name), None)
      }
      ignore(maybe_update_line_number_width(cm))
      for h in init_hooks {
        h(cm)
      }
    },
    () => end_operation(cm),
  )
  // Suppress optimizelegibility in Webkit, since it breaks text measuring on
  // line wrapping boundaries.
  if webkit &&
    options.line_wrapping &&
    @js.window().get_computed_style(display.line_div, "textRendering") ==
    "optimizelegibility" {
    display.line_div.set_style("textRendering", "auto")
  }
  cm
}

///|
/// Create an editor appended to `parent`.
pub fn Editor::create(
  parent : @js.Node,
  config~ : Json = Json::object(Map([])),
  doc? : Doc,
  setup? : (Options) -> Unit,
) -> Editor {
  Editor::new(Some(n => ignore(parent.append_child(n))), config~, doc?, setup?)
}

///|
extern "js" fn set_wrapper_editor_raw(n : @js.Node, cm : @js.JsVal) -> Unit = "(n, cm) => { n.CodeMirror = cm }"

///|
fn set_wrapper_editor(n : @js.Node, cm : Editor) -> Unit {
  set_wrapper_editor_raw(n, @js.JsVal::wrap(cm))
}

///|
extern "js" fn get_wrapper_editor_raw(n : @js.Node) -> @js.JsVal = "(n) => n.CodeMirror"

///|
/// Find the editor whose wrapper element is `n`, if any.
pub fn editor_of_wrapper(n : @js.Node) -> Editor? {
  let v = get_wrapper_editor_raw(n)
  if v.is_nullish() {
    None
  } else {
    Some(v.unsafe_cast())
  }
}

///|
fn is_mouse_like_touch_event(e : @js.Event) -> Bool {
  if e.touch_count() != 1 {
    return false
  }
  e.touch_radius_x(0) <= 1.0 && e.touch_radius_y(0) <= 1.0
}

///|
fn far_away(touch : Touch, other : Touch) -> Bool {
  match (other.left, other.top, touch.left, touch.top) {
    (Some(ol), Some(ot), Some(tl), Some(tt)) => {
      let dx = ol - tl
      let dy = ot - tt
      dx * dx + dy * dy > 20.0 * 20.0
    }
    _ => true
  }
}

///|
/// Attach the necessary event handlers when initializing the editor.
fn register_event_handlers(cm : Editor) -> Unit {
  let d = cm.display
  d.scroller.add_event_listener("mousedown", e => {
    run_in_op(cm, () => on_mouse_down(cm, e))
  })
  d.scroller.add_event_listener("dblclick", e => {
    if !signal_dom_event(cm, e) {
      e.prevent_default()
    }
  })
  // Some browsers fire contextmenu *after* opening the menu, at which point
  // we can't mess with it anymore. Context menu is handled in onMouseDown
  // for these browsers.
  d.scroller.add_event_listener("contextmenu", e => on_context_menu(cm, e))
  d.input
  .get_field()
  .add_event_listener("contextmenu", e => {
    if !d.scroller.contains_node(e.target()) {
      on_context_menu(cm, e)
    }
  })

  // Used to suppress mouse event handling when a touch happens
  let mut touch_finished = 0
  let mut prev_touch : Touch = {
    start: 0.0,
    moved: false,
    prev: None,
    left: None,
    top: None,
    end: 0.0,
  }
  let finish_touch = () => {
    match d.active_touch {
      Some(t) => {
        touch_finished = @js.set_timeout(() => d.active_touch = None, 1000)
        prev_touch = t
        prev_touch.end = @js.now()
      }
      None => ()
    }
  }
  d.scroller.add_event_listener("touchstart", e => {
    if !signal_dom_event(cm, e) &&
      !is_mouse_like_touch_event(e) &&
      !click_in_gutter(cm, e) {
      d.input.ensure_polled()
      @js.clear_timeout(touch_finished)
      let now = @js.now()
      let t : Touch = {
        start: now,
        moved: false,
        prev: if now - prev_touch.end <= 300.0 {
          Some(prev_touch)
        } else {
          None
        },
        left: None,
        top: None,
        end: 0.0,
      }
      if e.touch_count() == 1 {
        t.left = Some(e.touch_page_x(0))
        t.top = Some(e.touch_page_y(0))
      }
      d.active_touch = Some(t)
    }
  })
  d.scroller.add_event_listener("touchmove", _ => {
    match d.active_touch {
      Some(t) => t.moved = true
      None => ()
    }
  })
  d.scroller.add_event_listener("touchend", e => {
    match d.active_touch {
      Some(touch) =>
        if !event_in_widget(d, e) &&
          touch.left is Some(tl) &&
          !touch.moved &&
          @js.now() - touch.start < 300.0 {
          let pos = cm.coords_char(tl, touch.top.unwrap(), mode="page")
          let range = match touch.prev {
            None => Range::new(pos, pos)
            Some(p) =>
              if far_away(touch, p) {
                Range::new(pos, pos)
              } else {
                match p.prev {
                  Some(pp) if !far_away(touch, pp) =>
                    // Triple tap
                    Range::new(
                      Pos::new(pos.line, 0),
                      clip_pos(cm.doc, Pos::new(pos.line + 1, 0)),
                    )
                  _ =>
                    // Double tap
                    cm.find_word_at(pos)
                }
              }
          }
          cm.set_selection(range.anchor, head=range.head)
          cm.focus()
          e.prevent_default()
        }
      None => ()
    }
    finish_touch()
  })
  d.scroller.add_event_listener("touchcancel", _ => finish_touch())

  // Sync scrolling between fake scrollbars and real scrollable area,
  // ensure viewport is updated when scrolling.
  d.scroller.add_event_listener("scroll", _ => {
    if d.scroller.client_height() != 0.0 {
      update_scroll_top(cm, d.scroller.scroll_top())
      set_scroll_left(cm, d.scroller.scroll_left(), is_scroller=true)
      cm.emitter.signal("scroll", [Ed(cm)])
    }
  })

  // Listen to wheel events in order to try and update the viewport on time.
  d.scroller.add_event_listener("mousewheel", e => on_scroll_wheel(cm, e))
  d.scroller.add_event_listener("DOMMouseScroll", e => on_scroll_wheel(cm, e))

  // Prevent wrapper from ever scrolling
  d.wrapper.add_event_listener("scroll", _ => {
    d.wrapper.set_scroll_top(0.0)
    d.wrapper.set_scroll_left(0.0)
  })
  d.drag_functions = Some({
    enter: e => if !signal_dom_event(cm, e) { e.stop() },
    over: e => {
      if !signal_dom_event(cm, e) {
        on_drag_over(cm, e)
        e.stop()
      }
    },
    start: e => on_drag_start(cm, e),
    drop: e => run_in_op(cm, () => on_drop(cm, e)),
    leave: e => if !signal_dom_event(cm, e) { clear_drag_cursor(cm) },
  })
  let inp = d.input.get_field()
  inp.add_event_listener("keyup", e => on_key_up(cm, e))
  inp.add_event_listener("keydown", e => run_in_op(cm, () => on_key_down(cm, e)))
  inp.add_event_listener("keypress", e => {
    run_in_op(cm, () => on_key_press(cm, e))
  })
  inp.add_event_listener("focus", e => on_focus(cm, Some(e)))
  inp.add_event_listener("blur", e => on_blur(cm, Some(e)))
}
