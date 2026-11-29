// Editor options.

///|
let default_special_chars : @js.RegExp = @js.RegExp::new(
  "[\\u0000-\\u001f\\u007f-\\u009f\\u00ad\\u061c\\u200b\\u200e\\u200f\\u2028\\u2029\\u202d\\u202e\\u2066\\u2067\\u2069\\ufeff\\ufff9-\\ufffc]",
  flags="g",
)

///|
/// The default option values.
pub fn Options::default() -> Options {
  {
    value: "",
    mode: @mode.ModeSpec::new("null"),
    indent_unit: 2,
    indent_with_tabs: false,
    smart_indent: true,
    tab_size: 4,
    line_separator: None,
    special_chars: default_special_chars,
    special_char_placeholder: default_special_char_placeholder,
    electric_chars: true,
    input_style: if mobile {
      "contenteditable"
    } else {
      "textarea"
    },
    spellcheck: false,
    autocorrect: false,
    autocapitalize: false,
    rtl_move_visually: !windows,
    whole_line_update_before: true,
    theme: "default",
    key_map: "default",
    extra_keys: None,
    configure_mouse: None,
    line_wrapping: false,
    gutters: [],
    fixed_gutter: true,
    cover_gutter_next_to_scrollbar: false,
    scrollbar_style: "native",
    line_numbers: false,
    first_line_number: 1,
    line_number_formatter: i => i.to_string(),
    show_cursor_when_selecting: false,
    reset_selection_on_context_menu: true,
    line_wise_copy_cut: true,
    paste_lines_per_selection: true,
    selections_may_touch: false,
    read_only: "false",
    screen_reader_label: None,
    disable_input: false,
    drag_drop: true,
    allow_drop_file_types: None,
    cursor_blink_rate: 530,
    cursor_scroll_margin: 0.0,
    cursor_height: 1.0,
    single_cursor_height_per_line: true,
    work_time: 100,
    work_delay: 100,
    flatten_spans: true,
    add_mode_class: false,
    poll_interval: 100,
    undo_depth: 200,
    history_event_delay: 1250,
    viewport_margin: 10,
    max_highlight_length: 10000,
    move_input_with_cursor: true,
    tabindex: None,
    autofocus: false,
    direction: "ltr",
    phrases: None,
    custom_cursor: None,
    extra: Map([]),
    resolve_mode_option: None,
  }
}

///|
/// Handler for an addon-defined option: (editor, new value, old value).
/// The old value is None when called during initialization.
pub type OptionHandler = (Editor, Json, Json?) -> Unit

///|
priv struct ExtOption {
  default : Json
  handler : OptionHandler?
  not_on_init : Bool
}

///|
let ext_options : Map[String, ExtOption] = Map([])

///|
/// Define an addon option, with a default value and a change handler.
pub fn define_option(
  name : String,
  default : Json,
  handler? : OptionHandler,
  not_on_init~ : Bool = false,
) -> Unit {
  ext_options[name] = { default, handler, not_on_init, }
}

///|
/// The names of the options defined with `define_option` (by addons).
pub fn ext_option_names() -> Array[String] {
  ext_options.keys().collect()
}

///|
let init_hooks : Array[(Editor) -> Unit] = []

///|
/// Register a function to run for every newly created editor.
pub fn define_init_hook(f : (Editor) -> Unit) -> Unit {
  init_hooks.push(f)
}

///|
fn json_bool(j : Json) -> Bool {
  match j {
    True => true
    False | Null => false
    Number(n, ..) => n != 0.0
    String(s) => s != ""
    _ => true
  }
}

///|
fn json_int(j : Json, default : Int32) -> Int32 {
  match j {
    Number(n, ..) => n.to_int()
    String(s) => {
      let d = @js.parse_int(s, 10)
      if d.is_nan() {
        default
      } else {
        d.to_int()
      }
    }
    _ => default
  }
}

///|
fn json_double(j : Json, default : Double) -> Double {
  match j {
    Number(n, ..) => n
    _ => default
  }
}

///|
fn json_string(j : Json) -> String? {
  match j {
    String(s) => Some(s)
    _ => None
  }
}

///|
fn parse_gutters(j : Json) -> Array[GutterSpec] {
  match j {
    Array(arr) =>
      arr.filter_map(g => {
        match g {
          String(s) => Some({ class_name: s, style: None, })
          Object(o) =>
            match o.get("className") {
              Some(String(c)) =>
                Some({
                  class_name: c,
                  style: match o.get("style") {
                    Some(String(s)) => Some(s)
                    _ => None
                  },
                })
              _ => None
            }
          _ => None
        }
      })
    _ => []
  }
}

///|
fn gutters_to_json(g : Array[GutterSpec]) -> Json {
  Json::array(
    g.map(s => {
      match s.style {
        None => Json::string(s.class_name)
        Some(st) =>
          Json::object({
            "className": Json::string(s.class_name),
            "style": Json::string(st),
          })
      }
    }),
  )
}

///|
fn read_only_of_json(j : Json) -> String {
  match j {
    String("nocursor") => "nocursor"
    j => if json_bool(j) { "true" } else { "false" }
  }
}

///|
/// Build a keymap from a JSON object of key -> command name (or false).
pub fn KeyMap::from_json(j : Json) -> KeyMap? {
  guard j is Object(o) else { return None }
  let b = Map([])
  let fall = []
  for k, v in o {
    if k == "fallthrough" {
      match v {
        String(s) => fall.push(Named(s))
        Array(a) =>
          for x in a {
            if x is String(s) {
              fall.push(Named(s))
            }
          }
        _ => ()
      }
      continue
    }
    match v {
      String(s) => b[k] = Cmd(s)
      False => b[k] = Disabled
      _ => ()
    }
  }
  Some(normalize_key_map(KeyMap::new(b, fallthrough=fall)))
}

///|
/// Get an option's value as JSON.
pub fn Editor::get_option(self : Editor, name : String) -> Json {
  match name {
    "value" => Json::string(self.doc.get_value())
    _ => self.options.get_json(name)
  }
}

///|
/// Get an option's value as JSON.
pub fn Options::get_json(self : Options, name : String) -> Json {
  let o = self
  match name {
    "value" => Json::string(o.value)
    "mode" => o.mode.to_json()
    "indentUnit" => Json::number(o.indent_unit.to_double())
    "indentWithTabs" => Json::boolean(o.indent_with_tabs)
    "smartIndent" => Json::boolean(o.smart_indent)
    "tabSize" => Json::number(o.tab_size.to_double())
    "lineSeparator" =>
      match o.line_separator {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    "electricChars" => Json::boolean(o.electric_chars)
    "inputStyle" => Json::string(o.input_style)
    "spellcheck" => Json::boolean(o.spellcheck)
    "autocorrect" => Json::boolean(o.autocorrect)
    "autocapitalize" => Json::boolean(o.autocapitalize)
    "rtlMoveVisually" => Json::boolean(o.rtl_move_visually)
    "wholeLineUpdateBefore" => Json::boolean(o.whole_line_update_before)
    "theme" => Json::string(o.theme)
    "keyMap" => Json::string(o.key_map)
    "lineWrapping" => Json::boolean(o.line_wrapping)
    "gutters" => gutters_to_json(o.gutters)
    "fixedGutter" => Json::boolean(o.fixed_gutter)
    "coverGutterNextToScrollbar" =>
      Json::boolean(o.cover_gutter_next_to_scrollbar)
    "scrollbarStyle" => Json::string(o.scrollbar_style)
    "lineNumbers" => Json::boolean(o.line_numbers)
    "firstLineNumber" => Json::number(o.first_line_number.to_double())
    "showCursorWhenSelecting" => Json::boolean(o.show_cursor_when_selecting)
    "resetSelectionOnContextMenu" =>
      Json::boolean(o.reset_selection_on_context_menu)
    "lineWiseCopyCut" => Json::boolean(o.line_wise_copy_cut)
    "pasteLinesPerSelection" => Json::boolean(o.paste_lines_per_selection)
    "selectionsMayTouch" => Json::boolean(o.selections_may_touch)
    "readOnly" =>
      match o.read_only {
        "nocursor" => Json::string("nocursor")
        "true" => Json::boolean(true)
        _ => Json::boolean(false)
      }
    "screenReaderLabel" =>
      match o.screen_reader_label {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    "disableInput" => Json::boolean(o.disable_input)
    "dragDrop" => Json::boolean(o.drag_drop)
    "cursorBlinkRate" => Json::number(o.cursor_blink_rate.to_double())
    "cursorScrollMargin" => Json::number(o.cursor_scroll_margin)
    "cursorHeight" => Json::number(o.cursor_height)
    "singleCursorHeightPerLine" =>
      Json::boolean(o.single_cursor_height_per_line)
    "workTime" => Json::number(o.work_time.to_double())
    "workDelay" => Json::number(o.work_delay.to_double())
    "flattenSpans" => Json::boolean(o.flatten_spans)
    "addModeClass" => Json::boolean(o.add_mode_class)
    "pollInterval" => Json::number(o.poll_interval.to_double())
    "undoDepth" => Json::number(o.undo_depth.to_double())
    "historyEventDelay" => Json::number(o.history_event_delay.to_double())
    "viewportMargin" => Json::number(o.viewport_margin.to_double())
    "maxHighlightLength" => Json::number(o.max_highlight_length.to_double())
    "moveInputWithCursor" => Json::boolean(o.move_input_with_cursor)
    "tabindex" =>
      match o.tabindex {
        Some(t) => Json::number(t.to_double())
        None => Json::null()
      }
    "autofocus" => Json::boolean(o.autofocus)
    "direction" => Json::string(o.direction)
    _ =>
      match o.extra.get(name) {
        Some(v) => v
        None =>
          match ext_options.get(name) {
            Some(e) => e.default
            None => Json::null()
          }
      }
  }
}

///|
/// Store an option value. Returns false if the option is not known as a
/// core option (it is then stored in `extra`).
fn Options::store(self : Options, name : String, v : Json) -> Unit {
  match name {
    "value" =>
      match v {
        String(s) => self.value = s
        _ => ()
      }
    "mode" => self.mode = @mode.ModeSpec::from_json(v)
    "indentUnit" => self.indent_unit = json_int(v, 2)
    "indentWithTabs" => self.indent_with_tabs = json_bool(v)
    "smartIndent" => self.smart_indent = json_bool(v)
    "tabSize" => self.tab_size = json_int(v, 4)
    "lineSeparator" => self.line_separator = json_string(v)
    "specialChars" =>
      match v {
        String(s) => self.special_chars = @js.RegExp::new(s, flags="g")
        _ => ()
      }
    "electricChars" => self.electric_chars = json_bool(v)
    "inputStyle" => self.input_style = json_string(v).unwrap_or("textarea")
    "spellcheck" => self.spellcheck = json_bool(v)
    "autocorrect" => self.autocorrect = json_bool(v)
    "autocapitalize" => self.autocapitalize = json_bool(v)
    "rtlMoveVisually" => self.rtl_move_visually = json_bool(v)
    "wholeLineUpdateBefore" => self.whole_line_update_before = json_bool(v)
    "theme" => self.theme = json_string(v).unwrap_or("default")
    "keyMap" => self.key_map = json_string(v).unwrap_or("default")
    "extraKeys" => self.extra_keys = KeyMap::from_json(v)
    "lineWrapping" => self.line_wrapping = json_bool(v)
    "gutters" => self.gutters = parse_gutters(v)
    "fixedGutter" => self.fixed_gutter = json_bool(v)
    "coverGutterNextToScrollbar" =>
      self.cover_gutter_next_to_scrollbar = json_bool(v)
    "scrollbarStyle" =>
      self.scrollbar_style = match v {
        String(s) => s
        _ => "null"
      }
    "lineNumbers" => self.line_numbers = json_bool(v)
    "firstLineNumber" => self.first_line_number = json_int(v, 1)
    "showCursorWhenSelecting" => self.show_cursor_when_selecting = json_bool(v)
    "resetSelectionOnContextMenu" =>
      self.reset_selection_on_context_menu = json_bool(v)
    "lineWiseCopyCut" => self.line_wise_copy_cut = json_bool(v)
    "pasteLinesPerSelection" => self.paste_lines_per_selection = json_bool(v)
    "selectionsMayTouch" => self.selections_may_touch = json_bool(v)
    "readOnly" => self.read_only = read_only_of_json(v)
    "screenReaderLabel" =>
      self.screen_reader_label = match v {
        String("") => None
        String(s) => Some(s)
        _ => None
      }
    "disableInput" => self.disable_input = json_bool(v)
    "dragDrop" => self.drag_drop = json_bool(v)
    "allowDropFileTypes" =>
      self.allow_drop_file_types = match v {
        Array(a) => Some(a.filter_map(json_string))
        _ => None
      }
    "cursorBlinkRate" => self.cursor_blink_rate = json_int(v, 530)
    "cursorScrollMargin" => self.cursor_scroll_margin = json_double(v, 0.0)
    "cursorHeight" => self.cursor_height = json_double(v, 1.0)
    "singleCursorHeightPerLine" =>
      self.single_cursor_height_per_line = json_bool(v)
    "workTime" => self.work_time = json_int(v, 100)
    "workDelay" => self.work_delay = json_int(v, 100)
    "flattenSpans" => self.flatten_spans = json_bool(v)
    "addModeClass" => self.add_mode_class = json_bool(v)
    "pollInterval" => self.poll_interval = json_int(v, 100)
    "undoDepth" => self.undo_depth = json_int(v, 200)
    "historyEventDelay" => self.history_event_delay = json_int(v, 1250)
    "viewportMargin" =>
      self.viewport_margin = match v {
        Number(n, ..) => if n > 1.0e9 { 1 << 30 } else { n.to_int() }
        _ => 10
      }
    "maxHighlightLength" =>
      self.max_highlight_length = match v {
        Number(n, ..) => if n > 1.0e9 { 1 << 30 } else { n.to_int() }
        _ => 10000
      }
    "moveInputWithCursor" => self.move_input_with_cursor = json_bool(v)
    "tabindex" =>
      self.tabindex = match v {
        Number(n, ..) => Some(n.to_int())
        _ => None
      }
    "autofocus" => self.autofocus = json_bool(v)
    "direction" => self.direction = json_string(v).unwrap_or("ltr")
    "phrases" =>
      self.phrases = match v {
        Object(o) => {
          let m = Map([])
          for k, x in o {
            if x is String(s) {
              m[k] = s
            }
          }
          Some(m)
        }
        _ => None
      }
    _ => self.extra[name] = v
  }
}

///|
/// Set an option from a JSON value.
pub fn Editor::set_option(self : Editor, name : String, value : Json) -> Unit {
  let old = self.get_option(name)
  if old == value && name != "mode" {
    return
  }
  self.options.store(name, value)
  run_in_op(self, () => run_option_handler(self, name, value, Some(old)))
  self.emitter.signal("optionChange", [Ed(self), Str(name)])
}

///|
/// Set the extra key bindings.
pub fn Editor::set_extra_keys(self : Editor, keys : KeyMap?) -> Unit {
  self.options.extra_keys = keys
  self.emitter.signal("optionChange", [Ed(self), Str("extraKeys")])
}

///|
pub fn Editor::set_line_number_formatter(
  self : Editor,
  f : (Int32) -> String,
) -> Unit {
  self.options.line_number_formatter = f
  run_in_op(self, () => update_gutters(self))
}

///|
pub fn Editor::set_special_chars(self : Editor, re : @js.RegExp) -> Unit {
  self.options.special_chars = re
  run_in_op(self, () => {
    run_option_handler(self, "specialChars", Json::null(), Some(Json::null()))
  })
}

///|
pub fn Editor::set_special_char_placeholder(
  self : Editor,
  f : (String) -> @js.Node,
) -> Unit {
  self.options.special_char_placeholder = f
  self.refresh()
}

///|
pub fn Editor::set_configure_mouse(
  self : Editor,
  f : ((Editor, String, @js.Event) -> MouseConfig)?,
) -> Unit {
  self.options.configure_mouse = f
}

///|
/// Run the change handler for an option. `old` is None on initialization.
fn run_option_handler(
  cm : Editor,
  name : String,
  val : Json,
  old : Json?,
) -> Unit {
  let init = old is None
  match name {
    "value" => if !init { cm.doc.set_value(cm.options.value) }
    "mode" =>
      if !init {
        cm.doc.mode_option = cm.options.mode
        load_mode(cm)
      }
    "indentUnit" => if !init { load_mode(cm) }
    "tabSize" =>
      if !init {
        reset_mode_state(cm)
        clear_caches(cm)
        reg_change(cm)
      }
    "lineSeparator" => {
      let sep = cm.options.line_separator
      cm.doc.line_sep = sep
      match sep {
        Some(v) if v != "" => {
          let new_breaks = []
          let mut line_no = cm.doc.first
          cm.doc.iter_all(line => {
            let mut pos = 0
            while true {
              let found = index_of(line.text, v, from=pos)
              if found == -1 {
                break
              }
              pos = found + v.length()
              new_breaks.push(Pos::new(line_no, found))
            }
            line_no += 1
            false
          })
          for i = new_breaks.length() - 1; i >= 0; i = i - 1 {
            let b = new_breaks[i]
            replace_range_inner(
              cm.doc,
              cm.doc.split_lines(v),
              b,
              Pos::new(b.line, b.ch + v.length()),
              None,
            )
          }
        }
        _ => ()
      }
    }
    "specialChars" => {
      let val = cm.options.special_chars
      cm.state.special_chars = @js.RegExp::new(
        val.source() + (if val.matches("\t") { "" } else { "|\t" }),
        flags="g",
      )
      if !init {
        cm.refresh()
      }
    }
    "spellcheck" =>
      if !init {
        cm.get_input_field().set_bool_prop("spellcheck", cm.options.spellcheck)
      }
    "autocorrect" =>
      if !init {
        cm
        .get_input_field()
        .set_bool_prop("autocorrect", cm.options.autocorrect)
      }
    "autocapitalize" =>
      if !init {
        cm
        .get_input_field()
        .set_bool_prop("autocapitalize", cm.options.autocapitalize)
      }
    "theme" =>
      if !init {
        theme_changed(cm)
        update_gutters(cm)
      }
    "keyMap" => {
      let next = get_key_map_by_name(cm.options.key_map)
      let prev = match old {
        Some(String(o)) => get_key_map_by_name(o)
        _ => None
      }
      match prev {
        Some(p) =>
          match p.detach {
            Some(d) => d(cm, next)
            None => ()
          }
        None => ()
      }
      match next {
        Some(n) =>
          match n.attach {
            Some(a) => a(cm, prev)
            None => ()
          }
        None => ()
      }
    }
    "lineWrapping" => if !init { wrapping_changed(cm) }
    "gutters" | "lineNumbers" =>
      if !init {
        cm.display.gutter_specs = get_gutters(
          cm.options.gutters,
          cm.options.line_numbers,
        )
        update_gutters(cm)
      }
    "fixedGutter" =>
      if !init {
        cm.display.gutters.set_style(
          "left",
          if cm.options.fixed_gutter {
            px(compensate_for_h_scroll(cm.display))
          } else {
            "0"
          },
        )
        cm.refresh()
      }
    "coverGutterNextToScrollbar" => if !init { update_scrollbars(cm, None) }
    "scrollbarStyle" =>
      if !init {
        init_scrollbars(cm)
        update_scrollbars(cm, None)
        match cm.display.scrollbars {
          Some(s) => {
            s.set_scroll_top(cm.doc.scroll_top)
            s.set_scroll_left(cm.doc.scroll_left)
          }
          None => ()
        }
      }
    "firstLineNumber" | "lineNumberFormatter" => if !init { update_gutters(cm) }
    "showCursorWhenSelecting" | "cursorHeight" | "singleCursorHeightPerLine" =>
      if !init {
        update_selection(cm)
      }
    "readOnly" => {
      let v = cm.options.read_only
      if v == "nocursor" {
        on_blur(cm, None)
        cm.display.input.blur()
      }
      cm.display.input.read_only_changed(v)
    }
    "screenReaderLabel" =>
      cm.display.input.screen_reader_label_changed(
        cm.options.screen_reader_label,
      )
    "disableInput" =>
      if !init && !cm.options.disable_input {
        cm.display.input.reset(false)
      }
    "dragDrop" => drag_drop_changed(cm, cm.options.drag_drop, old)
    "flattenSpans" | "addModeClass" | "maxHighlightLength" =>
      if !init {
        reset_mode_state(cm)
      }
    "undoDepth" => cm.doc.history.undo_depth = cm.options.undo_depth
    "viewportMargin" => if !init { cm.refresh() }
    "moveInputWithCursor" =>
      if !cm.options.move_input_with_cursor {
        cm.display.input.reset_position()
      }
    "tabindex" =>
      match cm.options.tabindex {
        Some(t) => cm.display.input.get_field().set_tab_index(t)
        None => cm.display.input.get_field().remove_attribute("tabindex")
      }
    "direction" => if !init { cm.doc.set_direction(cm.options.direction) }
    _ =>
      match ext_options.get(name) {
        Some(e) =>
          match e.handler {
            Some(h) => if !(init && e.not_on_init) { h(cm, val, old) }
            None => ()
          }
        None => ()
      }
  }
}

///|
let core_option_names : Array[String] = [
  "value", "mode", "indentUnit", "tabSize", "lineSeparator", "specialChars", "spellcheck",
  "autocorrect", "autocapitalize", "theme", "keyMap", "lineWrapping", "gutters",
  "fixedGutter", "coverGutterNextToScrollbar", "scrollbarStyle", "lineNumbers", "firstLineNumber",
  "showCursorWhenSelecting", "cursorHeight", "readOnly", "screenReaderLabel", "disableInput",
  "dragDrop", "flattenSpans", "undoDepth", "viewportMargin", "moveInputWithCursor",
  "tabindex", "direction",
]

///|
/// The names of all options known to the core.
pub fn all_option_names() -> Array[String] {
  [
    "value", "mode", "indentUnit", "indentWithTabs", "smartIndent", "tabSize", "lineSeparator",
    "electricChars", "inputStyle", "spellcheck", "autocorrect", "autocapitalize",
    "rtlMoveVisually", "wholeLineUpdateBefore", "theme", "keyMap", "lineWrapping",
    "gutters", "fixedGutter", "coverGutterNextToScrollbar", "scrollbarStyle", "lineNumbers",
    "firstLineNumber", "showCursorWhenSelecting", "resetSelectionOnContextMenu",
    "lineWiseCopyCut", "pasteLinesPerSelection", "selectionsMayTouch", "readOnly",
    "screenReaderLabel", "disableInput", "dragDrop", "allowDropFileTypes", "cursorBlinkRate",
    "cursorScrollMargin", "cursorHeight", "singleCursorHeightPerLine", "workTime",
    "workDelay", "flattenSpans", "addModeClass", "pollInterval", "undoDepth", "historyEventDelay",
    "viewportMargin", "maxHighlightLength", "moveInputWithCursor", "tabindex", "autofocus",
    "direction", "phrases",
  ]
}

///|
fn drag_drop_changed(cm : Editor, value : Bool, old : Json?) -> Unit {
  let was_on = match old {
    Some(o) => json_bool(o)
    None => false
  }
  if value != was_on {
    guard cm.display.drag_functions is Some(funcs) else { return }
    let s = cm.display.scroller
    if value {
      s.add_event_listener("dragstart", funcs.start)
      s.add_event_listener("dragenter", funcs.enter)
      s.add_event_listener("dragover", funcs.over)
      s.add_event_listener("dragleave", funcs.leave)
      s.add_event_listener("drop", funcs.drop)
    } else {
      s.remove_event_listener("dragstart", funcs.start)
      s.remove_event_listener("dragenter", funcs.enter)
      s.remove_event_listener("dragover", funcs.over)
      s.remove_event_listener("dragleave", funcs.leave)
      s.remove_event_listener("drop", funcs.drop)
    }
  }
}

///|
fn wrapping_changed(cm : Editor) -> Unit {
  if cm.options.line_wrapping {
    add_class(cm.display.wrapper, "CodeMirror-wrap")
    cm.display.sizer.set_style("minWidth", "")
    cm.display.sizer_width = None
  } else {
    rm_class(cm.display.wrapper, "CodeMirror-wrap")
    find_max_line(cm)
  }
  estimate_line_heights(cm)
  reg_change(cm)
  clear_caches(cm)
  ignore(@js.set_timeout(() => update_scrollbars(cm, None), 100))
}
