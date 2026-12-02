// Indentation.

///|
let leading_ws_re2 : @js.RegExp = @js.RegExp::new("^\\s*")

///|
let non_ws_re : @js.RegExp = @js.RegExp::new("\\S")

///|
/// Indent the given line. `how` can be "smart", "add", "subtract", "prev",
/// or a number (as a string, e.g. "4" or "-2").
pub fn indent_line(
  cm : Editor,
  n : Int32,
  how : String,
  aggressive~ : Bool = false,
) -> Bool {
  let doc = cm.doc
  let mut how = how
  let mut state : &@mode.ModeState? = None
  if how == "smart" {
    // Fall back to "prev" when the mode doesn't have an indentation method.
    if !doc.mode.has_indent {
      how = "prev"
    } else {
      state = Some(get_context_before(doc, highlight_config(cm), n).state)
    }
  }
  let tab_size = cm.options.tab_size
  let line = get_line(doc, n)
  let cur_space = @mode.count_column(line.text, tab_size)
  line.set_state_after(None)
  let cur_space_string = leading_ws_re2.match_str(line.text).unwrap().text()
  let mut indentation = 0
  if !aggressive && !non_ws_re.matches(line.text) {
    indentation = 0
    how = "not"
  } else if how == "smart" {
    match
      state
      .unwrap()
      .indent(slice(line.text, cur_space_string.length()), line.text) {
      Some(i) if i <= 150 => indentation = i
      _ => {
        if !aggressive {
          return false
        }
        how = "prev"
      }
    }
  }
  if how == "prev" {
    indentation = if n > doc.first {
      @mode.count_column(get_line(doc, n - 1).text, tab_size)
    } else {
      0
    }
  } else if how == "add" {
    indentation = cur_space + cm.options.indent_unit
  } else if how == "subtract" {
    indentation = cur_space - cm.options.indent_unit
  } else if how != "smart" && how != "not" {
    let k = @js.parse_int(how, 10)
    if !k.is_nan() {
      indentation = cur_space + k.to_int()
    }
  }
  indentation = imax(0, indentation)
  let indent_string = StringBuilder()
  let mut pos = 0
  if cm.options.indent_with_tabs {
    for _ in 0..<(indentation / tab_size) {
      pos += tab_size
      indent_string.write_string("\t")
    }
  }
  if pos < indentation {
    indent_string.write_string(@mode.space_str(indentation - pos))
  }
  let indent_string = indent_string.to_string()
  if indent_string != cur_space_string {
    replace_range_inner(
      doc,
      [indent_string],
      Pos::new(n, 0),
      Pos::new(n, cur_space_string.length()),
      Some("+input"),
    )
    line.set_state_after(None)
    true
  } else {
    // Ensure that, if the cursor was in the whitespace at the start of the
    // line, it is moved to the end of that space.
    for i, range in doc.sel.ranges {
      if range.head.line == n && range.head.ch < cur_space_string.length() {
        let pos = Pos::new(n, cur_space_string.length())
        replace_one_selection(doc, i, Range::new(pos, pos))
        break
      }
    }
    false
  }
}
