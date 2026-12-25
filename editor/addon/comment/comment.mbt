// Commenting and uncommenting code (port of addon/comment/comment.js), and
// continuing comments on Enter (port of addon/comment/continuecomment.js).

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
/// Options for the comment functions; unset fields fall back to the mode.
pub struct CommentOptions {
  line_comment : String?
  block_comment_start : String?
  block_comment_end : String?
  block_comment_lead : String?
  /// Inserted after comment markers (default " ").
  padding : String?
  comment_blank_lines : Bool
  indent : Bool
  /// `None` stands for unset (which counts as true).
  mut full_lines : Bool?
}

///|
#alias(new, pending_deprecated="Use `CommentOptions(...)` instead")
pub fn CommentOptions::CommentOptions(
  line_comment? : String,
  block_comment_start? : String,
  block_comment_end? : String,
  block_comment_lead? : String,
  padding? : String,
  comment_blank_lines~ : Bool = false,
  indent~ : Bool = false,
  full_lines? : Bool,
) -> CommentOptions {
  {
    line_comment,
    block_comment_start,
    block_comment_end,
    block_comment_lead,
    padding,
    comment_blank_lines,
    indent,
    full_lines,
  }
}

///|
let non_ws : @js.RegExp = @js.RegExp::new("[^\\s\\u00a0]")

///|
extern "js" fn str_search(s : String, re : @js.RegExp) -> Int32 = "(s, r) => s.search(r)"

///|
fn first_non_ws(s : String) -> Int32 {
  let found = str_search(s, non_ws)
  if found == -1 {
    0
  } else {
    found
  }
}

///|
/// The first non-empty of two strings (the original's `a || b`).
fn or_str(a : String?, b : String?) -> String? {
  match a {
    Some(s) if s != "" => Some(s)
    _ =>
      match b {
        Some(s) if s != "" => Some(s)
        _ => None
      }
  }
}

///|
fn imin(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// The original's `a || b`, keeping `b` even when it is empty.
fn or_val(a : String?, b : String?) -> String? {
  match a {
    Some(s) if s != "" => Some(s)
    _ => b
  }
}

///|
fn line_of(cm : Editor, n : Int32) -> String? {
  cm.get_doc().get_line(n)
}

///|
fn line_str(cm : Editor, n : Int32) -> String {
  line_of(cm, n).unwrap_or("")
}

///|
fn token_type(cm : Editor, pos : Pos) -> String {
  cm.get_token_type_at(pos).unwrap_or("null")
}

///|
let string_re : @js.RegExp = @js.RegExp::new("\\bstring\\b")

///|
let quote_start_re : @js.RegExp = @js.RegExp::new("^[\\'\\\"\\`]")

///|
let comment_word_re : @js.RegExp = @js.RegExp::new("\\bcomment\\b")

///|
let comment_re : @js.RegExp = @js.RegExp::new("comment")

///|
/// Rough heuristic to try and detect lines that are part of multi-line
/// string.
fn probably_inside_string(cm : Editor, pos : Pos, line : String) -> Bool {
  string_re.matches(token_type(cm, Pos::new(pos.line, 0))) &&
  !quote_start_re.matches(line)
}

///|
fn get_mode(cm : Editor, pos : Pos) -> @mode.Mode {
  let mode = cm.get_mode()
  if mode.get_prop("useInnerComments") is Some(False) || !mode.has_inner_mode {
    mode
  } else {
    cm.get_mode_at(pos)
  }
}

///|
/// A position at the end of line `line`.
fn line_end(line : Int32) -> Pos {
  Pos::new(line, 1 << 30)
}

///|
fn padding(options : CommentOptions) -> String {
  options.padding.unwrap_or(" ")
}

///|
fn slice(s : String, from : Int32, to : Int32) -> String {
  @js.str_slice(s, from, to)
}

///|
/// Comment out the lines from `from` to `to` with line comments.
pub fn line_comment(
  cm : Editor,
  from : Pos,
  to : Pos,
  options : CommentOptions,
) -> Unit {
  let mode = get_mode(cm, from)
  guard line_of(cm, from.line) is Some(first_line) else { return }
  if probably_inside_string(cm, from, first_line) {
    return
  }
  guard or_str(options.line_comment, mode.line_comment) is Some(comment_string) else {
    if or_str(options.block_comment_start, mode.block_comment_start) is Some(_) {
      options.full_lines = Some(true)
      block_comment(cm, from, to, options)
    }
    return
  }
  let end = imin(
    if to.ch != 0 || to.line == from.line {
      to.line + 1
    } else {
      to.line
    },
    cm.get_doc().last_line() + 1,
  )
  let pad = padding(options)
  let blank_lines = options.comment_blank_lines || from.line == to.line
  cm.operation(() => {
    if options.indent {
      let mut base_string : String? = None
      for i = from.line; i < end; i = i + 1 {
        let line = line_str(cm, i)
        let whitespace = if str_search(line, non_ws) == -1 {
          line
        } else {
          slice(line, 0, first_non_ws(line))
        }
        match base_string {
          Some(b) if b.length() <= whitespace.length() => ()
          _ => base_string = Some(whitespace)
        }
      }
      let base_string = base_string.unwrap_or("")
      for i = from.line; i < end; i = i + 1 {
        let line = line_str(cm, i)
        let mut cut = base_string.length()
        if !blank_lines && !non_ws.matches(line) {
          continue
        }
        if slice(line, 0, cut) != base_string {
          cut = first_non_ws(line)
        }
        cm.replace_range(
          base_string + comment_string + pad,
          Pos::new(i, 0),
          to=Pos::new(i, cut),
        )
      }
    } else {
      for i = from.line; i < end; i = i + 1 {
        if blank_lines || non_ws.matches(line_str(cm, i)) {
          cm.replace_range(comment_string + pad, Pos::new(i, 0))
        }
      }
    }
  })
}

///|
/// Wrap the range from `from` to `to` in a block comment.
pub fn block_comment(
  cm : Editor,
  from : Pos,
  to : Pos,
  options : CommentOptions,
) -> Unit {
  let mode = get_mode(cm, from)
  let start_string = or_str(
    options.block_comment_start,
    mode.block_comment_start,
  )
  let end_string = or_str(options.block_comment_end, mode.block_comment_end)
  guard (start_string, end_string) is (Some(start_string), Some(end_string)) else {
    if or_str(options.line_comment, mode.line_comment) is Some(_) &&
      options.full_lines != Some(false) {
      line_comment(cm, from, to, options)
    }
    return
  }
  if comment_word_re.matches(token_type(cm, Pos::new(from.line, 0))) {
    return
  }
  let doc = cm.get_doc()
  let mut end = imin(to.line, doc.last_line())
  if end != from.line && to.ch == 0 && non_ws.matches(line_str(cm, end)) {
    end -= 1
  }
  let pad = padding(options)
  if from.line > end {
    return
  }
  cm.operation(() => {
    if options.full_lines != Some(false) {
      let last_line_has_text = non_ws.matches(line_str(cm, end))
      cm.replace_range(pad + end_string, line_end(end))
      cm.replace_range(start_string + pad, Pos::new(from.line, 0))
      match or_val(options.block_comment_lead, mode.block_comment_lead) {
        Some(lead) =>
          for i = from.line + 1; i <= end; i = i + 1 {
            if i != end || last_line_has_text {
              cm.replace_range(lead + pad, Pos::new(i, 0))
            }
          }
        None => ()
      }
    } else {
      let at_cursor = @selection.cmp(doc.get_cursor(which="to"), to) == 0
      let empty = !doc.something_selected()
      cm.replace_range(end_string, to)
      if at_cursor {
        doc.set_selection(
          if empty {
            to
          } else {
            doc.get_cursor(which="from")
          },
          head=to,
        )
      }
      cm.replace_range(start_string, from)
    }
  })
}

///|
/// Remove line or block comments in the range. Returns whether it found
/// something to uncomment.
pub fn uncomment(
  cm : Editor,
  from : Pos,
  to : Pos,
  options : CommentOptions,
) -> Bool {
  let mode = get_mode(cm, from)
  let doc = cm.get_doc()
  let end = imin(
    if to.ch != 0 || to.line == from.line {
      to.line
    } else {
      to.line - 1
    },
    doc.last_line(),
  )
  let start = imin(from.line, end)
  // Try finding line comments
  let pad = padding(options)
  match or_str(options.line_comment, mode.line_comment) {
    Some(line_string) => {
      let lines = []
      let mut ok = true
      for i = start; i <= end; i = i + 1 {
        let line = line_str(cm, i)
        let mut found = @js.str_index_of(line, line_string, 0)
        if found > -1 &&
          !comment_re.matches(token_type(cm, Pos::new(i, found + 1))) {
          found = -1
        }
        if found == -1 && non_ws.matches(line) {
          ok = false
          break
        }
        if found > -1 && non_ws.matches(slice(line, 0, found)) {
          ok = false
          break
        }
        lines.push(line)
      }
      if ok {
        let mut did_something = false
        cm.operation(() => {
          for i = start; i <= end; i = i + 1 {
            let line = lines[i - start]
            let pos = @js.str_index_of(line, line_string, 0)
            let mut end_pos = pos + line_string.length()
            if pos < 0 {
              continue
            }
            if slice(line, end_pos, end_pos + pad.length()) == pad {
              end_pos += pad.length()
            }
            did_something = true
            cm.replace_range("", Pos::new(i, pos), to=Pos::new(i, end_pos))
          }
        })
        if did_something {
          return true
        }
      }
    }
    None => ()
  }
  // Try block comments
  let start_string = or_str(
    options.block_comment_start,
    mode.block_comment_start,
  )
  let end_string = or_str(options.block_comment_end, mode.block_comment_end)
  guard (start_string, end_string) is (Some(start_string), Some(end_string)) else {
    return false
  }
  let lead = or_str(options.block_comment_lead, mode.block_comment_lead)
  let start_line = line_str(cm, start)
  let open = @js.str_index_of(start_line, start_string, 0)
  if open == -1 {
    return false
  }
  let end_line = if end == start { start_line } else { line_str(cm, end) }
  let close = @js.str_index_of(
    end_line,
    end_string,
    if end == start {
      open + start_string.length()
    } else {
      0
    },
  )
  let inside_start = Pos::new(start, open + 1)
  let inside_end = Pos::new(end, close + 1)
  if close == -1 ||
    !comment_re.matches(token_type(cm, inside_start)) ||
    !comment_re.matches(token_type(cm, inside_end)) ||
    @js.str_index_of(
      doc.get_range(inside_start, inside_end, line_sep="\n"),
      end_string,
      0,
    ) >
    -1 {
    return false
  }
  // Avoid killing block comments completely outside the selection.
  // Positions of the last startString before the start of the selection,
  // and the first endString after it.
  let mut last_start = @js.str_last_index_of(start_line, start_string, from.ch)
  let mut first_end = if last_start == -1 {
    -1
  } else {
    @js.str_index_of(
      slice(start_line, 0, from.ch),
      end_string,
      last_start + start_string.length(),
    )
  }
  if last_start != -1 &&
    first_end != -1 &&
    first_end + end_string.length() != from.ch {
    return false
  }
  // Positions of the first endString after the end of the selection, and
  // the last startString before it.
  first_end = @js.str_index_of(end_line, end_string, to.ch)
  let almost_last_start = @js.str_last_index_of(
    slice(end_line, to.ch, end_line.length()),
    start_string,
    first_end - to.ch,
  )
  last_start = if first_end == -1 || almost_last_start == -1 {
    -1
  } else {
    to.ch + almost_last_start
  }
  if first_end != -1 && last_start != -1 && last_start != to.ch {
    return false
  }
  cm.operation(() => {
    cm.replace_range(
      "",
      Pos::new(
        end,
        close -
        (if pad != "" && slice(end_line, close - pad.length(), close) == pad {
          pad.length()
        } else {
          0
        }),
      ),
      to=Pos::new(end, close + end_string.length()),
    )
    let mut open_end = open + start_string.length()
    if pad != "" && slice(start_line, open_end, open_end + pad.length()) == pad {
      open_end += pad.length()
    }
    cm.replace_range("", Pos::new(start, open), to=Pos::new(start, open_end))
    match lead {
      Some(lead) =>
        for i = start + 1; i <= end; i = i + 1 {
          let line = line_str(cm, i)
          let found = @js.str_index_of(line, lead, 0)
          if found == -1 || non_ws.matches(slice(line, 0, found)) {
            continue
          }
          let mut found_end = found + lead.length()
          if pad != "" &&
            slice(line, found_end, found_end + pad.length()) == pad {
            found_end += pad.length()
          }
          cm.replace_range("", Pos::new(i, found), to=Pos::new(i, found_end))
        }
      None => ()
    }
  })
  true
}

///|
/// Toggle comments on the selected lines: uncomment them if they are
/// commented, comment them out otherwise.
pub fn toggle_comment(cm : Editor, options : CommentOptions) -> Unit {
  let mut min_line = 1 << 30
  let ranges = cm.list_selections()
  let mut mode : String? = None
  for i = ranges.length() - 1; i >= 0; i = i - 1 {
    let from = ranges[i].from()
    let mut to = ranges[i].to()
    if from.line >= min_line {
      continue
    }
    if to.line >= min_line {
      to = Pos::new(min_line, 0)
    }
    min_line = from.line
    match mode {
      None =>
        if uncomment(cm, from, to, options) {
          mode = Some("un")
        } else {
          line_comment(cm, from, to, options)
          mode = Some("line")
        }
      Some("un") => ignore(uncomment(cm, from, to, options))
      _ => line_comment(cm, from, to, options)
    }
  }
}

///|
/// The options used when none are given (shared, like the original's).
let no_options : CommentOptions = CommentOptions::new()

///|
fn init {
  @core.define_command("toggleComment", cm => toggle_comment(cm, no_options))
}
