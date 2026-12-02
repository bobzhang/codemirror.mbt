// Continuing Markdown lists on Enter (port of addon/edit/continuelist.js).

///|
let list_re : RegExp = RegExp::new(
  (
    #|^(\s*)(>[> ]*|[*+-] \[[x ]\]\s|[*+-]\s|(\d+)([.)]))(\s*)
  ),
)

///|
let empty_list_re : RegExp = RegExp::new(
  (
    #|^(\s*)(>[> ]*|[*+-] \[[x ]\]|[*+-]|(\d+)[.)])(\s*)$
  ),
)

///|
let unordered_list_re : RegExp = RegExp::new("[*+-]\\s")

///|
let blank_re : RegExp = RegExp::new("^\\s*$")

///|
let quote_end_re : RegExp = RegExp::new(">\\s*$")

///|
fn group(m : @js.Match, i : Int32) -> String {
  m.group(i).unwrap_or("undefined")
}

///|
extern "js" fn parse_int(s : String) -> Double = "(s) => parseInt(s, 10)"

///|
extern "js" fn number_string(d : Double) -> String = "(d) => String(d)"

///|
extern "js" fn js_replace(s : String, re : RegExp, rep : String) -> String = "(s, r, p) => s.replace(r, p)"

///|
fn run_newline_and_indent(cm : Editor) -> Unit raise {
  cm.exec_command("newlineAndIndent")
}

///|
/// The `newlineAndIndentContinueMarkdownList` command.
pub fn newline_and_indent_continue_markdown_list(cm : Editor) -> Unit raise {
  if input_disabled(cm) {
    raise @commands.Pass
  }
  let ranges = cm.list_selections()
  let replacements = []
  for range in ranges {
    let pos = range.head()
    // If we're not in Markdown mode, fall back to normal newlineAndIndent
    let (inner_mode, eol_state) = @mode.inner_mode(
      cm.get_mode(),
      cm.get_state_after(line=pos.line),
    )
    if inner_mode.name != "markdown" &&
      inner_mode.helper_type != Some("markdown") {
      run_newline_and_indent(cm)
      return
    }
    let in_list = !(eol_state.get("list") is False)
    let in_quote = !(eol_state.get("quote") is Number(0.0, ..))
    let line = cm.get_line(pos.line).unwrap_or("")
    let m = list_re.match_str(line)
    let cursor_before_bullet = blank_re.matches(@js.str_slice(line, 0, pos.ch))
    guard m is Some(m) &&
      range.empty() &&
      (in_list || in_quote) &&
      !cursor_before_bullet else {
      run_newline_and_indent(cm)
      return
    }
    if empty_list_re.matches(line) {
      let end_of_quote = in_quote && quote_end_re.matches(line)
      let end_of_list = !quote_end_re.matches(line)
      if end_of_quote || end_of_list {
        cm.replace_range(
          "",
          Pos::new(pos.line, 0),
          to=Pos::new(pos.line, pos.ch + 1),
        )
      }
      replacements.push("\n")
    } else {
      let indent = group(m, 1)
      let after = group(m, 5)
      let marker = group(m, 2)
      let numbered = !(unordered_list_re.matches(marker) ||
        @js.str_index_of(marker, ">", 0) >= 0)
      let bullet = if numbered {
        number_string(parse_int(group(m, 3)) + 1.0) + group(m, 4)
      } else {
        js_replace(marker, RegExp::new("x"), " ")
      }
      replacements.push("\n" + indent + bullet + after)
      if numbered {
        increment_remaining_markdown_list_numbers(cm, pos)
      }
    }
  }
  cm.replace_selections(replacements)
}

///|
/// Auto-updating Markdown list numbers when a new item is added to the
/// middle of a list.
fn increment_remaining_markdown_list_numbers(cm : Editor, pos : Pos) -> Unit {
  let start_line = pos.line
  let mut look_ahead = 0
  let mut skip_count = 0
  guard list_re.match_str(cm.get_line(start_line).unwrap_or("undefined"))
    is Some(start_item) else {
    return
  }
  let start_indent = group(start_item, 1)
  while true {
    look_ahead += 1
    let next_line_number = start_line + look_ahead
    let next_line = cm.get_line(next_line_number).unwrap_or("undefined")
    guard list_re.match_str(next_line) is Some(next_item) else { break }
    let next_indent = group(next_item, 1)
    let new_number = parse_int(group(start_item, 3)) +
      look_ahead.to_double() -
      skip_count.to_double()
    let next_number = parse_int(group(next_item, 3))
    let mut item_number = next_number
    if start_indent == next_indent && !next_number.is_nan() {
      if new_number == next_number {
        item_number = next_number + 1.0
      }
      if new_number > next_number {
        item_number = new_number + 1.0
      }
      cm.replace_range(
        js_replace(
          next_line,
          list_re,
          next_indent +
          number_string(item_number) +
          group(next_item, 4) +
          group(next_item, 5),
        ),
        Pos::new(next_line_number, 0),
        to=Pos::new(next_line_number, next_line.length()),
      )
    } else {
      if start_indent.length() > next_indent.length() {
        return
      }
      // This doesn't run if the next line immediately indents, as it is not
      // clear of the users intention (new indented item or same level)
      if start_indent.length() < next_indent.length() && look_ahead == 1 {
        return
      }
      skip_count += 1
    }
  }
}

///|
fn init {
  @core.define_command(
    "newlineAndIndentContinueMarkdownList", newline_and_indent_continue_markdown_list,
  )
}
