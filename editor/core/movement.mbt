// Cursor movement helpers.

///|
fn move_char_logically(line : Line, ch : Int32, dir : Int32) -> Int32? {
  let target = @commands.skip_extending_chars(line.text, ch + dir, dir)
  if target < 0 || target > line.text.length() {
    None
  } else {
    Some(target)
  }
}

///|
fn move_logically(line : Line, start : Pos, dir : Int32) -> Pos? {
  match move_char_logically(line, start.ch, dir) {
    None => None
    Some(ch) =>
      Some(
        Pos::new(start.line, ch, sticky=if dir < 0 { After } else { Before }),
      )
  }
}

///|
fn end_of_line(
  visually : Bool,
  host : &CommandHost,
  line_obj : Line,
  line_no : Int32,
  dir : Int32,
) -> Pos {
  let mut dir = dir
  if visually {
    let direction = host.doc().direction
    if direction == "rtl" {
      dir = -dir
    }
    match get_order(line_obj, direction) {
      Parts(order) => {
        let part = if dir < 0 { lst(order) } else { order[0] }
        let move_in_storage_order = (dir < 0) == (part.level == 1)
        let sticky : Sticky = if move_in_storage_order { After } else { Before }
        let mut ch = 0
        // With a wrapped rtl chunk (possibly spanning multiple bidi parts),
        // it could be that the last bidi part is not on the last visual
        // line.
        if part.level > 0 || direction == "rtl" {
          let layout = host.layout_line(line_obj)
          ch = if dir < 0 { line_obj.text.length() - 1 } else { 0 }
          let target_top = layout.char_top(ch)
          ch = find_first(
            c => layout.char_top(c) == target_top,
            if (dir < 0) == (part.level == 1) {
              part.from
            } else {
              part.to - 1
            },
            ch,
          )
          if sticky == Before {
            ch = move_char_logically(line_obj, ch, 1).unwrap_or(ch)
          }
        } else {
          ch = if dir < 0 { part.to } else { part.from }
        }
        return Pos::new(line_no, ch, sticky~)
      }
      _ => ()
    }
  }
  Pos::new(
    line_no,
    if dir < 0 {
      line_obj.text.length()
    } else {
      0
    },
    sticky=if dir < 0 { Before } else { After },
  )
}

///|
fn move_visually(
  host : &CommandHost,
  line : Line,
  start : Pos,
  dir : Int32,
) -> Pos? {
  let direction = host.doc().direction
  guard get_order(line, direction) is Parts(bidi) else {
    move_logically(line, start, dir)
  }
  let start = if start.ch >= line.text.length() {
    Pos::new(start.line, line.text.length(), sticky=Before)
  } else if start.ch <= 0 {
    Pos::new(start.line, 0, sticky=After)
  } else {
    start
  }
  let part_pos = @model.get_bidi_part_at(bidi, start.ch, start.sticky).unwrap_or(
    0,
  )
  let part = bidi[part_pos]
  if direction == "ltr" &&
    part.level % 2 == 0 &&
    (if dir > 0 { part.to > start.ch } else { part.from < start.ch }) {
    // Case 1: We move within an ltr part in an ltr editor.
    return move_logically(line, start, dir)
  }
  let mv = (pos : Int32, dir : Int32) => move_char_logically(line, pos, dir)
  let mut layout : &LineLayout? = None
  let get_wrapped_line_extent = (ch : Int32) => {
    if !host.line_wrapping() {
      return (0, line.text.length())
    }
    let l = match layout {
      Some(l) => l
      None => {
        let l = host.layout_line(line)
        layout = Some(l)
        l
      }
    }
    l.wrapped_extent(ch)
  }
  let wrapped_line_extent = get_wrapped_line_extent(
    if start.sticky == Some(Before) {
      mv(start.ch, -1).unwrap_or(0)
    } else {
      start.ch
    },
  )
  if direction == "rtl" || part.level == 1 {
    let move_in_storage_order = (part.level == 1) == (dir < 0)
    match mv(start.ch, if move_in_storage_order { 1 } else { -1 }) {
      Some(ch) =>
        if (if !move_in_storage_order {
            ch >= part.from && ch >= wrapped_line_extent.0
          } else {
            ch <= part.to && ch <= wrapped_line_extent.1
          }) {
          // Case 2: We move within an rtl part or in an rtl editor on the
          // same visual line
          return Some(
            Pos::new(
              start.line,
              ch,
              sticky=if move_in_storage_order { Before } else { After },
            ),
          )
        }
      None => ()
    }
  }

  // Case 3: Could not move within this bidi part in this visual line, so
  // leave the current bidi part
  let search_in_visual_line = (
    part_pos : Int32,
    dir : Int32,
    ext : (Int32, Int32),
  ) => {
    let get_res = (ch : Int32, move_in_storage_order : Bool) => {
      if move_in_storage_order {
        Pos::new(start.line, mv(ch, 1).unwrap_or(ch), sticky=Before)
      } else {
        Pos::new(start.line, ch, sticky=After)
      }
    }
    let mut part_pos = part_pos
    while part_pos >= 0 && part_pos < bidi.length() {
      let part = bidi[part_pos]
      let move_in_storage_order = (dir > 0) == (part.level != 1)
      let ch = if move_in_storage_order {
        ext.0
      } else {
        mv(ext.1, -1).unwrap_or(-1)
      }
      if part.from <= ch && ch < part.to {
        return Some(get_res(ch, move_in_storage_order))
      }
      let ch = if move_in_storage_order {
        part.from
      } else {
        mv(part.to, -1).unwrap_or(-1)
      }
      if ext.0 <= ch && ch < ext.1 {
        return Some(get_res(ch, move_in_storage_order))
      }
      part_pos += dir
    }
    None
  }

  // Case 3a: Look for other bidi parts on the same visual line
  match search_in_visual_line(part_pos + dir, dir, wrapped_line_extent) {
    Some(r) => return Some(r)
    None => ()
  }

  // Case 3b: Look for other bidi parts on the next visual line
  let next_ch = if dir > 0 {
    Some(wrapped_line_extent.1)
  } else {
    mv(wrapped_line_extent.0, -1)
  }
  match next_ch {
    Some(nc) =>
      if !(dir > 0 && nc == line.text.length()) {
        match
          search_in_visual_line(
            if dir > 0 {
              0
            } else {
              bidi.length() - 1
            },
            dir,
            get_wrapped_line_extent(nc),
          ) {
          Some(r) => return Some(r)
          None => ()
        }
      }
    None => ()
  }
  // Case 4: Nowhere to move
  None
}

///|
/// Helper for deleting text near the selection(s), used to implement
/// backspace, delete, and similar functionality.
pub fn delete_near_selection(
  host : &CommandHost,
  compute : (Range) -> (Pos, Pos),
) -> Unit {
  let doc = host.doc()
  let ranges = doc.sel.ranges
  let kill : Array[(Pos, Pos)] = []
  // Build up a set of ranges to kill first, merging overlapping ranges.
  for r in ranges {
    let mut to_kill = compute(r)
    while kill.length() > 0 && cmp(to_kill.0, lst(kill).1) <= 0 {
      let replaced = kill.pop().unwrap()
      if cmp(replaced.0, to_kill.0) < 0 {
        to_kill = (replaced.0, to_kill.1)
        break
      }
    }
    kill.push(to_kill)
  }
  // Next, remove those actual ranges.
  host.run_op(() => {
    for i = kill.length() - 1; i >= 0; i = i - 1 {
      replace_range_inner(doc, [""], kill[i].0, kill[i].1, Some("+delete"))
    }
    host.ensure_cursor_visible()
  })
}

///|
pub fn Editor::find_pos_h(
  self : Editor,
  from : Pos,
  amount : Int32,
  unit : String,
  visually~ : Bool = false,
) -> Pos {
  find_pos_h_by(self, from, amount, unit, visually)
}

///|
/// `amount` steps of horizontal motion (negative to go left).
fn find_pos_h_by(
  host : &CommandHost,
  from : Pos,
  amount : Int32,
  unit : String,
  visually : Bool,
) -> Pos {
  let mut dir = 1
  let mut amount = amount
  if amount < 0 {
    dir = -1
    amount = -amount
  }
  let mut cur = clip_pos(host.doc(), from)
  for _ in 0..<amount {
    cur = find_pos_h(host, cur, dir, unit, visually)
    if cur.hit_side {
      break
    }
  }
  cur
}

///|
pub fn Editor::move_h(self : Editor, dir : Int32, unit : String) -> Unit {
  move_h(self, dir, unit)
}

///|
/// Move each cursor horizontally, or collapse each selection to its side.
fn move_h(host : &CommandHost, dir : Int32, unit : String) -> Unit {
  host.run_op(() => {
    let doc = host.doc()
    doc.extend_selections_by(
      range => {
        if host.shift_held() || doc.extending || range.empty() {
          find_pos_h(host, range.head, dir, unit, host.rtl_move_visually())
        } else if dir < 0 {
          range.from()
        } else {
          range.to()
        }
      },
      origin="+move",
    )
  })
}

///|
pub fn Editor::delete_h(self : Editor, dir : Int32, unit : String) -> Unit {
  delete_h(self, dir, unit)
}

///|
/// Delete the selections, or from each cursor by one unit.
fn delete_h(host : &CommandHost, dir : Int32, unit : String) -> Unit {
  host.run_op(() => {
    let doc = host.doc()
    let sel = doc.sel
    if sel.something_selected() {
      doc.replace_selection("", origin="+delete")
    } else {
      delete_near_selection(host, range => {
        let other = find_pos_h(host, range.head, dir, unit, false)
        if dir < 0 {
          (other, range.head)
        } else {
          (range.head, other)
        }
      })
    }
  })
}

///|
pub fn Editor::find_pos_v(
  self : Editor,
  from : Pos,
  amount : Int32,
  unit : String,
  goal_column? : Double,
) -> Pos {
  find_pos_v_by(self, from, amount, unit, goal_column)
}

///|
/// `amount` steps of vertical motion (negative to go up), keeping the goal
/// column if given.
fn find_pos_v_by(
  host : &CommandHost,
  from : Pos,
  amount : Int32,
  unit : String,
  goal_column : Double?,
) -> Pos {
  let mut dir = 1
  let mut x = goal_column
  let mut amount = amount
  if amount < 0 {
    dir = -1
    amount = -amount
  }
  let mut cur = clip_pos(host.doc(), from)
  for _ in 0..<amount {
    let coords = host.cursor_box(cur)
    match x {
      None => x = Some(coords.left)
      Some(xv) => coords.left = xv
    }
    cur = find_pos_v(host, coords, dir, unit)
    if cur.hit_side {
      break
    }
  }
  cur
}

///|
pub fn Editor::move_v(self : Editor, dir : Int32, unit : String) -> Unit {
  move_v(self, dir, unit)
}

///|
/// Move each cursor vertically, keeping goal columns, or collapse each
/// selection to its side.
fn move_v(host : &CommandHost, dir : Int32, unit : String) -> Unit {
  host.run_op(() => {
    let doc = host.doc()
    let goals = []
    let collapse = !host.shift_held() &&
      !doc.extending &&
      doc.sel.something_selected()
    doc.extend_selections_by(
      range => {
        if collapse {
          return if dir < 0 { range.from() } else { range.to() }
        }
        let head_pos = host.cursor_box(range.head)
        match range.goal_column {
          Some(g) => head_pos.left = g
          None => ()
        }
        goals.push(head_pos.left)
        let pos = find_pos_v(host, head_pos, dir, unit)
        if unit == "page" && physical_equal(range, doc.sel.primary()) {
          host.scroll_by(host.char_box(pos).top - head_pos.top)
        }
        pos
      },
      origin="+move",
    )
    if goals.length() > 0 {
      for i, r in doc.sel.ranges {
        if i < goals.length() {
          r.set_goal_column(goals[i])
        }
      }
    }
  })
}

///|
/// Find the word at the given position (as returned by coordsChar).
pub fn Editor::find_word_at(self : Editor, pos : Pos) -> Range {
  find_word_at(self, pos)
}

///|
/// The word (or run of whitespace or punctuation) around a position.
fn find_word_at(host : &CommandHost, pos : Pos) -> Range {
  let doc = host.doc()
  let line = get_line(doc, pos.line).text
  let mut start = pos.ch
  let mut end = pos.ch
  if line != "" {
    let word_char = host.word_char(pos)
    if (pos.sticky == Some(Before) || end == line.length()) && start != 0 {
      start -= 1
    } else {
      end += 1
    }
    let start_char = char_at(line, start)
    let check : (String) -> Bool = if word_char(start_char) {
      word_char
    } else if @commands.is_space_char(start_char) {
      ch => @commands.is_space_char(ch)
    } else {
      ch => !@commands.is_space_char(ch) && !is_word_char(ch)
    }
    while start > 0 && check(char_at(line, start - 1)) {
      start -= 1
    }
    while end < line.length() && check(char_at(line, end)) {
      end += 1
    }
  }
  Range::new(Pos::new(pos.line, start), Pos::new(pos.line, end))
}

///|
/// Used for horizontal relative motion. Dir is -1 or 1 (left or right),
/// unit can be "codepoint", "char", "column" (like char, but doesn't cross
/// line boundaries), "word" (across next word), or "group" (to the start of
/// next group of word or non-word-non-whitespace chars). The resulting
/// position will have hit_side=true if it reached the end of the document.
fn find_pos_h(
  host : &CommandHost,
  pos : Pos,
  dir : Int32,
  unit : String,
  visually : Bool,
) -> Pos {
  let doc = host.doc()
  let old_pos = pos
  let orig_dir = dir
  let mut pos = pos
  let mut dir = dir
  let mut line_obj = get_line(doc, pos.line)
  let line_dir = if visually && doc.direction == "rtl" { -dir } else { dir }
  let find_next_line = () => {
    let l = pos.line + line_dir
    if l < doc.first || l >= doc.first + doc.size() {
      return false
    }
    pos = Pos::new(l, pos.ch, sticky?=pos.sticky)
    line_obj = get_line(doc, l)
    true
  }
  let move_once = (bound_to_line : Bool) => {
    let next = if unit == "codepoint" {
      let ch = code_at(line_obj.text, pos.ch + (if dir > 0 { 0 } else { -1 }))
      if ch < 0 {
        None
      } else {
        let astral = if dir > 0 {
          ch >= 0xD800 && ch < 0xDC00
        } else {
          ch >= 0xDC00 && ch < 0xDFFF
        }
        Some(
          Pos::new(
            pos.line,
            imax(
              0,
              imin(
                line_obj.text.length(),
                pos.ch + dir * (if astral { 2 } else { 1 }),
              ),
            ),
          ),
        )
      }
    } else if visually {
      move_visually(host, line_obj, pos, dir)
    } else {
      move_logically(line_obj, pos, dir)
    }
    match next {
      None =>
        if !bound_to_line && find_next_line() {
          pos = end_of_line(visually, host, line_obj, pos.line, line_dir)
        } else {
          return false
        }
      Some(n) => pos = n
    }
    true
  }
  if unit == "char" || unit == "codepoint" {
    ignore(move_once(false))
  } else if unit == "column" {
    ignore(move_once(true))
  } else if unit == "word" || unit == "group" {
    let mut saw_type : String? = None
    let group = unit == "group"
    let word_char = host.word_char(pos)
    let mut first = true
    while true {
      if dir < 0 && !move_once(!first) {
        break
      }
      let c = char_at(line_obj.text, pos.ch)
      let cur = if c == "" { "\n" } else { c }
      let mut ty = if word_char(cur) {
        Some("w")
      } else if group && cur == "\n" {
        Some("n")
      } else if !group || @commands.is_space_char(cur) {
        None
      } else {
        Some("p")
      }
      if group && !first && ty is None {
        ty = Some("s")
      }
      if saw_type is Some(st) && Some(st) != ty {
        if dir < 0 {
          dir = 1
          ignore(move_once(false))
          pos = Pos::new(pos.line, pos.ch, sticky=After)
        }
        break
      }
      if ty is Some(_) {
        saw_type = ty
      }
      if dir > 0 && !move_once(!first) {
        break
      }
      first = false
    }
  }
  let result = skip_atomic_or_start(doc, pos, Some(old_pos), orig_dir, true)
  if equal_cursor_pos(old_pos, result) {
    return Pos::new(result.line, result.ch, sticky?=result.sticky).with_hit_side()
  }
  result
}

///|
/// For relative vertical movement. Dir may be -1 or 1. Unit can be "page"
/// or "line". The resulting position will have hit_side=true if it reached
/// the end of the document.
fn find_pos_v(
  host : &CommandHost,
  pos : Coords,
  dir : Int32,
  unit : String,
) -> Pos {
  let doc = host.doc()
  let x = pos.left
  let mut y = 0.0
  if unit == "page" {
    let move_amount = dmax(host.page_height() - 0.5 * host.text_height(), 3.0)
    y = (if dir > 0 { pos.bottom } else { pos.top }) +
      dir.to_double() * move_amount
  } else if unit == "line" {
    y = if dir > 0 { pos.bottom + 3.0 } else { pos.top - 3.0 }
  }
  while true {
    let target = host.hit_test(x, y)
    if target.outside == 0 {
      return target
    }
    if (if dir < 0 { y <= 0.0 } else { y >= doc.height() }) {
      return target.with_hit_side()
    }
    y += dir.to_double() * 5.0
  }
  abort("unreachable")
}
