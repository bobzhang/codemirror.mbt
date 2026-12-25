// Hard-wrapping paragraphs (port of addon/wrap/hardwrap.js).

///|
using @core {type Editor}

///|
using @selection {type Pos}

///|
using @js {type RegExp, type JsVal}

///|
pub struct WrapOptions {
  /// The column to wrap at (default 80).
  column : Int32?
  /// Where breaks may go: tested on two-character strings (default
  /// `/\s\S|-[^\.\d]/`).
  wrap_on : RegExp?
  force_break : Bool
  kill_trailing_space : Bool
  paragraph_start : RegExp?
  paragraph_end : RegExp?
}

///|
#alias(new, pending_deprecated="Use `WrapOptions(...)` instead")
pub fn WrapOptions::WrapOptions(
  column? : Int32,
  wrap_on? : RegExp,
  force_break~ : Bool = true,
  kill_trailing_space~ : Bool = true,
  paragraph_start? : RegExp,
  paragraph_end? : RegExp,
) -> WrapOptions {
  {
    column,
    wrap_on,
    force_break,
    kill_trailing_space,
    paragraph_start,
    paragraph_end,
  }
}

///|
let non_space_re : RegExp = RegExp::new("\\S")

///|
fn helper_re(cm : Editor, pos : Pos, name : String) -> RegExp? {
  match cm.get_helper(pos, name) {
    Some(v) if !v.is_nullish() => Some(RegExp::from_jsval(v))
    _ => None
  }
}

///|
fn find_paragraph(
  cm : Editor,
  pos : Pos,
  options : WrapOptions,
) -> (Int32, Int32) {
  let start_re = match options.paragraph_start {
    Some(r) => Some(r)
    None => helper_re(cm, pos, "paragraphStart")
  }
  let mut start = pos.line
  while start > cm.first_line() {
    let line = cm.get_line(start).unwrap_or("undefined")
    match start_re {
      Some(re) if re.matches(line) => break
      _ => ()
    }
    if !non_space_re.matches(line) {
      start += 1
      break
    }
    start -= 1
  }
  let end_re = match options.paragraph_end {
    Some(r) => Some(r)
    None => helper_re(cm, pos, "paragraphEnd")
  }
  let mut end = pos.line + 1
  while end <= cm.last_line() {
    let line = cm.get_line(end).unwrap_or("undefined")
    match end_re {
      Some(re) if re.matches(line) => {
        end += 1
        break
      }
      _ => ()
    }
    if !non_space_re.matches(line) {
      break
    }
    end += 1
  }
  (start, end)
}

///|
let leading_ws_re : RegExp = RegExp::new("^[ \\t]*")

///|
let leading_space_re : RegExp = RegExp::new("^\\s*")

///|
fn leading(re : RegExp, s : String) -> String {
  match re.match_str(s) {
    Some(m) => m.text()
    None => ""
  }
}

///|
fn char_at(s : String, i : Int32) -> String {
  @js.str_char_at(s, i)
}

///|
fn find_break_point(
  text : String,
  column : Int32,
  wrap_on : RegExp,
  kill_trailing_space : Bool,
  force_break : Bool,
) -> (Int32, Int32) {
  let mut at = column
  while at < text.length() && char_at(text, at) == " " {
    at += 1
  }
  while at > 0 {
    if wrap_on.matches(@js.str_slice(text, at - 1, at + 1)) {
      break
    }
    at -= 1
  }
  if !force_break && at <= leading(leading_ws_re, text).length() {
    // didn't find a break point before column, in non-forceBreak mode try
    // to find one after 'column'.
    at = column + 1
    while at < text.length() - 1 {
      if wrap_on.matches(@js.str_slice(text, at - 1, at + 1)) {
        break
      }
      at += 1
    }
  }
  let mut first = true
  while true {
    let mut end_of_text = at
    if kill_trailing_space {
      while char_at(text, end_of_text - 1) == " " {
        end_of_text -= 1
      }
    }
    if end_of_text == 0 && first {
      at = column
    } else {
      return (end_of_text, at)
    }
    first = false
  }
  (at, at)
}

///|
priv struct Change {
  text : Array[String]
  from : Pos
  to : Pos
}

///|
let default_wrap_on : RegExp = RegExp::new("\\s\\S|-[^\\.\\d]")

///|
/// Wrap the text between `from` and `to`. Returns the changed range.
pub fn wrap_range(
  cm : Editor,
  from : Pos,
  to : Pos,
  options : WrapOptions,
) -> (Pos, Pos)? {
  let from = cm.clip_pos(from)
  let to = cm.clip_pos(to)
  let mut column = match options.column {
    Some(c) if c != 0 => c
    _ => 80
  }
  let wrap_on = options.wrap_on.unwrap_or(default_wrap_on)
  let force_break = options.force_break
  let kill_trailing = options.kill_trailing_space
  let changes : Array[Change] = []
  let mut cur_line = ""
  let mut cur_no = from.line
  let lines = cm.get_doc().get_range_lines(from, to)
  if lines.length() == 0 {
    return None
  }
  let leading_space = leading(leading_ws_re, lines[0])
  if leading_space.length() >= column {
    column = leading_space.length() + 1
  }
  for i in 0..<lines.length() {
    let mut text = lines[i]
    let old_len = cur_line.length()
    let mut space_inserted = 0
    if cur_line != "" &&
      text != "" &&
      !wrap_on.matches(
        char_at(cur_line, cur_line.length() - 1) + char_at(text, 0),
      ) {
      cur_line += " "
      space_inserted = 1
    }
    let mut space_trimmed = ""
    if i != 0 {
      space_trimmed = leading(leading_space_re, text)
      text = @js.str_slice(text, space_trimmed.length(), text.length())
    }
    cur_line += text
    if i != 0 {
      let first_break = if cur_line.length() > column &&
        leading_space == space_trimmed {
        Some(
          find_break_point(
            cur_line, column, wrap_on, kill_trailing, force_break,
          ),
        )
      } else {
        None
      }
      // If this isn't broken, or is broken at a different point, remove old
      // break
      match first_break {
        Some((f, t)) if f == old_len && t == old_len + space_inserted => {
          cur_line = leading_space + text
          cur_no += 1
        }
        _ =>
          changes.push({
            text: [if space_inserted != 0 { " " } else { "" }],
            from: Pos::new(cur_no, old_len),
            to: Pos::new(cur_no + 1, space_trimmed.length()),
          })
      }
    }
    while cur_line.length() > column {
      let (bp_from, bp_to) = find_break_point(
        cur_line, column, wrap_on, kill_trailing, force_break,
      )
      if bp_from != bp_to ||
        (force_break && leading_space != @js.str_slice(cur_line, 0, bp_to)) {
        changes.push({
          text: ["", leading_space],
          from: Pos::new(cur_no, bp_from),
          to: Pos::new(cur_no, bp_to),
        })
        cur_line = leading_space +
          @js.str_slice(cur_line, bp_to, cur_line.length())
        cur_no += 1
      } else {
        break
      }
    }
  }
  if changes.length() == 0 {
    return None
  }
  cm.operation(() => {
    let sep = cm.get_doc().line_separator()
    for change in changes {
      cm.replace_range(change.text.join(sep), change.from, to=change.to)
    }
  })
  let last = changes[changes.length() - 1]
  // CodeMirror.changeEnd
  let n = last.text.length()
  let end = Pos::new(
    last.from.line + n - 1,
    last.text[n - 1].length() + (if n == 1 { last.from.ch } else { 0 }),
  )
  Some((changes[0].from, end))
}

///|
/// Wrap the paragraph at `pos` (default: the cursor).
pub fn wrap_paragraph(
  cm : Editor,
  pos? : Pos,
  options : WrapOptions,
) -> (Pos, Pos)? {
  let pos = pos.unwrap_or(cm.get_cursor())
  let (from, to) = find_paragraph(cm, pos, options)
  wrap_range(cm, Pos::new(from, 0), Pos::new(to - 1, 1 << 30), options)
}

///|
/// Wrap all paragraphs between `from` and `to`. Like the original, it stops
/// wrapping (going backwards) after the first paragraph that changed.
pub fn wrap_paragraphs_in_range(
  cm : Editor,
  from : Pos,
  to : Pos,
  options : WrapOptions,
) -> (Pos, Pos)? {
  let paras = []
  let mut line = from.line
  while line <= to.line {
    let para = find_paragraph(cm, Pos::new(line, 0), options)
    paras.push(para)
    line = para.1
  }
  let mut made_change = None
  if paras.length() > 0 {
    cm.operation(() => {
      for i = paras.length() - 1; i >= 0; i = i - 1 {
        if made_change is None {
          made_change = wrap_range(
            cm,
            Pos::new(paras[i].0, 0),
            Pos::new(paras[i].1 - 1, 1 << 30),
            options,
          )
        }
      }
    })
  }
  made_change
}

///|
/// The `wrapLines` command: wrap the selected lines (or the paragraphs at
/// the cursors).
pub fn wrap_lines(cm : Editor) -> Unit {
  cm.operation(() => {
    let ranges = cm.list_selections()
    let mut at = cm.last_line() + 1
    for i = ranges.length() - 1; i >= 0; i = i - 1 {
      let range = ranges[i]
      let (from, to) = if range.empty() {
        let (pf, pt) = find_paragraph(cm, range.head(), WrapOptions::new())
        (Pos::new(pf, 0), cm.clip_pos(Pos::new(pt - 1, 1 << 30)))
      } else {
        (range.from(), range.to())
      }
      if to.line >= at {
        continue
      }
      at = from.line
      ignore(wrap_range(cm, from, to, WrapOptions::new()))
    }
  })
}

///|
fn wrap_options_of_js(o : JsVal) -> WrapOptions {
  if o.is_nullish() {
    return WrapOptions::new()
  }
  let re = (k : String) => {
    let v = o.get(k)
    if v.truthy() {
      Some(RegExp::from_jsval(v))
    } else {
      None
    }
  }
  let col = o.get("column")
  WrapOptions::new(
    column?=if col.truthy() { Some(col.as_int()) } else { None },
    wrap_on?=re("wrapOn"),
    force_break=!o.get("forceBreak").strict_eq(JsVal::from_bool(false)),
    kill_trailing_space=!o
      .get("killTrailingSpace")
      .strict_eq(JsVal::from_bool(false)),
    paragraph_start?=re("paragraphStart"),
    paragraph_end?=re("paragraphEnd"),
  )
}

///|
fn range_to_js(r : (Pos, Pos)?) -> JsVal {
  match r {
    Some((from, to)) => {
      let o = JsVal::object()
      o.set("from", @jsapi.pos_to_js(from))
      o.set("to", @jsapi.pos_to_js(to))
      o
    }
    None => JsVal::null()
  }
}

///|
fn init {
  @core.define_command("wrapLines", cm => wrap_lines(cm))
  @jsapi.define_extension("wrapParagraph", (cm, args) => {
    let pos = args.index(0)
    range_to_js(
      wrap_paragraph(
        @jsapi.editor_of_js(cm),
        pos?=if pos.truthy() { Some(@jsapi.pos_of_js(pos)) } else { None },
        wrap_options_of_js(args.index(1)),
      ),
    )
  })
  @jsapi.define_extension("wrapRange", (cm, args) => {
    range_to_js(
      wrap_range(
        @jsapi.editor_of_js(cm),
        @jsapi.pos_of_js(args.index(0)),
        @jsapi.pos_of_js(args.index(1)),
        wrap_options_of_js(args.index(2)),
      ),
    )
  })
  @jsapi.define_extension("wrapParagraphsInRange", (cm, args) => {
    range_to_js(
      wrap_paragraphs_in_range(
        @jsapi.editor_of_js(cm),
        @jsapi.pos_of_js(args.index(0)),
        @jsapi.pos_of_js(args.index(1)),
        wrap_options_of_js(args.index(2)),
      ),
    )
  })
}
