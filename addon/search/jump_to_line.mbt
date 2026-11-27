// Jumping to a line (port of addon/search/jump-to-line.js).

///|
fn get_jump_dialog(cm : Editor) -> String {
  cm.phrase("Jump to line:") +
  " <input type=\"text\" style=\"width: 10em\" class=\"CodeMirror-search-field\"/> <span style=\"color: #888\" class=\"CodeMirror-search-hint\">" +
  cm.phrase("(Use line:column or scroll% syntax)") +
  "</span>"
}

///|
extern "js" fn js_number(s : String) -> Double = "(s) => Number(s)"

///|
extern "js" fn to_int_js(d : Double) -> Int32 = "(d) => d | 0"

///|
let sign_re : RegExp = RegExp::new("^[-+]")

///|
fn interpret_line(cm : Editor, s : String) -> Double {
  let num = js_number(s)
  if sign_re.matches(s) {
    cm.get_cursor().line.to_double() + num
  } else {
    num - 1.0
  }
}

///|
extern "js" fn set_cursor_js(cm : JsVal, line : Double, ch : Double) -> Unit = "(cm, l, c) => cm.setCursor(l, c)"

///|
/// Move the cursor (the original passes unvalidated numbers to setCursor).
fn set_cursor(cm : Editor, line : Double, ch : Double) -> Unit {
  let w = @jsapi.editor_to_js(cm)
  if w.is_nullish() {
    cm
    .get_doc()
    .set_selection(cm.clip_pos(Pos::new(to_int_js(line), to_int_js(ch))))
  } else {
    set_cursor_js(w, line, ch)
  }
}

///|
let line_col_re : RegExp = RegExp::new(
  "^\\s*([\\+\\-]?\\d+)\\s*\\:\\s*(\\d+)\\s*$",
)

///|
let percent_re : RegExp = RegExp::new("^\\s*([\\+\\-]?\\d+(\\.\\d+)?)\\%\\s*")

///|
let line_re : RegExp = RegExp::new("^\\s*\\:?\\s*([\\+\\-]?\\d+)\\s*")

///|
extern "js" fn math_round(d : Double) -> Double = "(d) => Math.round(d)"

///|
/// The `jumpToLine` command: ask for `line[:column]`, `+n`/`-n` or `n%`.
pub fn jump_to_line(cm : Editor) -> Unit {
  let cur = cm.get_cursor()
  ignore(
    @dialog.open_dialog(
      cm,
      Html(get_jump_dialog(cm)),
      (pos_str, _) => {
        if pos_str == "" {
          return
        }
        match line_col_re.match_str(pos_str) {
          Some(m) => {
            set_cursor(
              cm,
              interpret_line(cm, m.group(1).unwrap_or("")),
              js_number(m.group(2).unwrap_or("")),
            )
            return
          }
          None => ()
        }
        match percent_re.match_str(pos_str) {
          Some(m) => {
            let g = m.group(1).unwrap_or("")
            let mut line = math_round(
              cm.get_doc().line_count().to_double() * js_number(g) / 100.0,
            )
            if sign_re.matches(g) {
              line = cur.line.to_double() + line + 1.0
            }
            set_cursor(cm, line - 1.0, cur.ch.to_double())
            return
          }
          None => ()
        }
        match line_re.match_str(pos_str) {
          Some(m) =>
            set_cursor(
              cm,
              interpret_line(cm, m.group(1).unwrap_or("")),
              cur.ch.to_double(),
            )
          None => ()
        }
      },
      options=@dialog.DialogOptions::new(
        value=(cur.line + 1).to_string() + ":" + cur.ch.to_string(),
        select_value_on_open=true,
        bottom=search_bottom(cm),
      ),
    ),
  )
}

///|
fn init {
  @core.define_command("jumpToLine", cm => jump_to_line(cm))
  // The default key map exists once the core is initialized.
  @jsapi.register_installer(cmjs => {
    match @core.get_key_map_by_name("default") {
      Some(km) => km.bindings()["Alt-G"] = Cmd("jumpToLine")
      None => ()
    }
    cmjs
    .get("keyMap")
    .get("default")
    .set("Alt-G", JsVal::from_string("jumpToLine"))
  })
}
