// Line indentation.

///|
/// How to indent a line.
#derive(Debug, Eq)
pub(all) enum IndentHow {
  /// As the mode computes it (falling back to `Prev` for a mode that cannot).
  Smart
  /// Like the previous line.
  Prev
  /// One indent unit more.
  Add
  /// One indent unit less.
  Subtract
  /// This many columns more (or fewer, if negative).
  By(Int32)
  /// Remove the indentation: what CodeMirror does for a request it does not
  /// recognise (such as the string "2", as opposed to the number 2).
  Clear
}

///|
/// The request a CodeMirror `how` string names: "smart", "prev", "add" or
/// "subtract"; any other string is `Clear`.
pub fn IndentHow::from_name(name : String) -> IndentHow {
  match name {
    "smart" => Smart
    "prev" => Prev
    "add" => Add
    "subtract" => Subtract
    _ => Clear
  }
}

///|
/// The options indentation reads.
pub(all) struct IndentOptions {
  /// The width of a tab, in columns.
  tab_size : Int32
  /// Columns per indent level (`Add`, `Subtract`).
  indent_unit : Int32
  /// Whether to indent with tabs as far as they go.
  indent_with_tabs : Bool
}

///|
/// The widest indentation `indent_line` builds, in columns.
let max_indentation : Int32 = 1_000_000

///|
/// Indent line `n` (CodeMirror's `indentLine`). Unless `aggressive`, a
/// whitespace-only line loses its indentation, and when the mode cannot
/// compute an indentation (or computes one past 150 columns) the line is
/// left alone; with `aggressive`, those lines are indented and the previous
/// line's indentation is used instead. Smart indentation reads the mode
/// state through `highlight`. Returns whether a new indentation was
/// requested (a change filter may still cancel the edit); when not, a cursor
/// inside the indentation moves to its end. Runs in the document host's
/// operation, starting one if needed.
///
/// `options` is read twice, as upstream reads the editor options: the tab
/// size before asking the mode, the indent unit and use of tabs after (a
/// mode's indentation may change them). A tab size of 0 counts as 8, as in
/// `StringStream`, here and in `highlight`. A missing line, or a request for
/// more than a million columns, leaves the document alone and returns false.
pub fn indent_line(
  doc : Doc,
  n : Int32,
  how : IndentHow,
  options : () -> IndentOptions,
  highlight : HighlightConfig,
  aggressive~ : Bool = false,
) -> Bool {
  guard is_line(doc, n) else { return false }
  let highlight = highlight.with_tab_fallback()
  doc.ensure_operation_val(() => {
    indent_line_in_op(doc, n, how, options, highlight, aggressive)
  })
}

///|
fn indent_line_in_op(
  doc : Doc,
  n : Int32,
  how : IndentHow,
  options : () -> IndentOptions,
  highlight : HighlightConfig,
  aggressive : Bool,
) -> Bool {
  let mut how = how
  let mut state : &@mode.ModeState? = None
  // When the mode's state was read. A callback (tokenizing, the mode's
  // answer, the options) that changes the document meanwhile makes the
  // answer stale, and the line is left alone.
  let mut stamp : ExactStamp? = None
  if how is Smart {
    if !doc.mode.has_indent {
      how = Prev
    } else if doc.mode.exact_indent {
      let (exact, taken) = exact_state_stamped(doc, highlight, n)
      guard taken.current(doc) else { return false }
      state = Some(exact)
      stamp = Some(taken)
    } else {
      let taken = { generation: doc.exact.generation, }
      state = Some(state_before(doc, highlight, n))
      guard taken.current(doc) else { return false }
      stamp = Some(taken)
    }
  }
  let stale = () => stamp is Some(stamp) && !stamp.current(doc)
  let tab_size = match options().tab_size {
    0 => 8
    t => t
  }
  if stale() {
    return false
  }
  let line = get_line(doc, n)
  let text = line.text
  let cur_space = @mode.count_column(text, tab_size)
  line.set_state_after(None)
  let space_end = @tokenizer.whitespace_end(text, 0)
  let cur_space_string = text[:space_end].to_owned()
  let mut indentation = 0
  let text_after = text[space_end:].to_owned()
  // The mode's richer answer, asked even about a whitespace-only line, so
  // that `Keep` can keep it.
  let decision = match state {
    Some(state) => state.indent_decision(text_after, text, tab_size)
    None => None
  }
  if stale() || decision is Some(Keep) {
    return false
  }
  if !aggressive && space_end == text.length() {
    // A blank line: indent to nothing.
    how = Clear
  } else if state is Some(state) {
    // CodeMirror's Pass, or a column past 150: keep the line, or on Enter
    // take the previous line's indentation.
    let mut passed = false
    match decision {
      Some(Column(i)) => if i <= 150 { indentation = i } else { passed = true }
      Some(Default) => how = Prev
      Some(Pass | Keep) => passed = true
      None =>
        match state.indent(text_after, text) {
          Some(i) if i <= 150 => indentation = i
          _ => passed = true
        }
    }
    if stale() {
      return false
    }
    if passed {
      if !aggressive {
        return false
      }
      how = Prev
    }
  }
  let options = options()
  // Reading the options may have changed the document too.
  if stale() {
    return false
  }
  match how {
    Prev =>
      indentation = if n > doc.first {
        @mode.count_column(get_line(doc, n - 1).text, tab_size)
      } else {
        0
      }
    Add => indentation = offset_columns(cur_space, options.indent_unit)
    Subtract => indentation = offset_columns(cur_space, -options.indent_unit)
    By(k) => indentation = offset_columns(cur_space, k)
    Clear => indentation = 0
    Smart => ()
  }
  if indentation > max_indentation {
    // Past any real indentation (upstream would build the string and stall).
    return false
  }
  if indentation < 0 {
    indentation = 0
  }
  let indent_string = StringBuilder()
  let mut pos = 0
  if options.indent_with_tabs {
    for _ in 0..<(indentation / tab_size) {
      pos += tab_size
      indent_string.write_char('\t')
    }
  }
  // Spaces written out (`space_str` keeps every shorter run).
  for _ in pos..<indentation {
    indent_string.write_char(' ')
  }
  let indent_string = indent_string.to_string()
  if indent_string != cur_space_string {
    replace_range_inner(
      doc,
      [indent_string],
      Pos::new(n, 0),
      Pos::new(n, space_end),
      Some("+input"),
    )
    line.set_state_after(None)
    true
  } else {
    // If the cursor was in the whitespace at the start of the line, move it
    // to the end of that space.
    for i, range in doc.sel.ranges {
      if range.head.line == n && range.head.ch < space_end {
        let pos = Pos::new(n, space_end)
        replace_one_selection(doc, i, Range::new(pos, pos))
        break
      }
    }
    false
  }
}

///|
/// The config with a tab size of 0 read as 8, as `StringStream` reads it
/// (state lookup divides by the tab size).
fn HighlightConfig::with_tab_fallback(
  self : HighlightConfig,
) -> HighlightConfig {
  if self.tab_size == 0 {
    { ..self, tab_size: 8, }
  } else {
    self
  }
}

///|
/// `cur + k` columns, in 64 bits so a huge offset cannot wrap around: at
/// least 0, and past `max_indentation` only to say it is too wide.
fn offset_columns(cur : Int32, k : Int32) -> Int32 {
  let wide = cur.to_int64() + k.to_int64()
  if wide > max_indentation.to_int64() {
    max_indentation + 1
  } else if wide < 0L {
    0
  } else {
    wide.to_int()
  }
}

///|
/// Indent the selected lines (CodeMirror's `indentSelection`): every line a
/// nonempty range covers, and the line of each cursor (aggressively), each
/// line once. A range that started at column 0 keeps starting there; after
/// indenting the primary cursor's line, `ensure_cursor_visible` is called.
/// `options` is as for `indent_line`, and `highlight` is read for each line
/// (indenting one may change the host's options). Runs in the document
/// host's operation, starting one if needed.
pub fn indent_selection(
  doc : Doc,
  how : IndentHow,
  options : () -> IndentOptions,
  highlight : () -> HighlightConfig,
  ensure_cursor_visible~ : () -> Unit = () => (),
) -> Unit {
  doc.ensure_operation(() => {
    let ranges = doc.sel.ranges
    let mut end = -1
    for i, range in ranges {
      if !range.empty() {
        let from = range.from()
        let to = range.to()
        let start = imax(end, from.line)
        end = imin(doc.last_line(), to.line - (if to.ch != 0 { 0 } else { 1 })) +
          1
        for j in start..<end {
          ignore(indent_line(doc, j, how, options, highlight()))
        }
        let new_ranges = doc.sel.ranges
        if from.ch == 0 &&
          ranges.length() == new_ranges.length() &&
          new_ranges[i].from().ch > 0 {
          // A callback may have changed the document: where the range
          // started may be gone.
          replace_one_selection(
            doc,
            i,
            Range::new(clip_pos(doc, from), new_ranges[i].to()),
            scroll=false,
          )
        }
      } else if range.head.line > end {
        ignore(
          indent_line(
            doc,
            range.head.line,
            how,
            options,
            highlight(),
            aggressive=true,
          ),
        )
        end = range.head.line
        if i == doc.sel.prim_index {
          ensure_cursor_visible()
        }
      }
    }
  })
}
