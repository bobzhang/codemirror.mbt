// Cursor movement helpers.

///|
fn move_char_logically(line : Line, ch : Int32, dir : Int32) -> Int32? {
  let target = skip_extending_chars(line.text, ch + dir, dir)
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
  cm : Editor,
  line_obj : Line,
  line_no : Int32,
  dir : Int32,
) -> Pos {
  let mut dir = dir
  if visually {
    if cm.doc.direction == "rtl" {
      dir = -dir
    }
    match get_order(line_obj, cm.doc.direction) {
      Parts(order) => {
        let part = if dir < 0 { lst(order) } else { order[0] }
        let move_in_storage_order = (dir < 0) == (part.level == 1)
        let sticky : Sticky = if move_in_storage_order { After } else { Before }
        let mut ch = 0
        // With a wrapped rtl chunk (possibly spanning multiple bidi parts),
        // it could be that the last bidi part is not on the last visual
        // line.
        if part.level > 0 || cm.doc.direction == "rtl" {
          let prep = prepare_measure_for_line(cm, line_obj)
          ch = if dir < 0 { line_obj.text.length() - 1 } else { 0 }
          let target_top = measure_char_prepared(cm, prep, ch).top
          ch = find_first(
            c => measure_char_prepared(cm, prep, c).top == target_top,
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
fn move_visually(cm : Editor, line : Line, start : Pos, dir : Int32) -> Pos? {
  guard get_order(line, cm.doc.direction) is Parts(bidi) else {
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
  if cm.doc.direction == "ltr" &&
    part.level % 2 == 0 &&
    (if dir > 0 { part.to > start.ch } else { part.from < start.ch }) {
    // Case 1: We move within an ltr part in an ltr editor.
    return move_logically(line, start, dir)
  }
  let mv = (pos : Int32, dir : Int32) => move_char_logically(line, pos, dir)
  let mut prep : PreparedMeasure? = None
  let get_wrapped_line_extent = (ch : Int32) => {
    if !cm.options.line_wrapping {
      return (0, line.text.length())
    }
    let p = match prep {
      Some(p) => p
      None => {
        let p = prepare_measure_for_line(cm, line)
        prep = Some(p)
        p
      }
    }
    wrapped_line_extent_char(cm, line, Some(p), ch)
  }
  let wrapped_line_extent = get_wrapped_line_extent(
    if start.sticky == Some(Before) {
      mv(start.ch, -1).unwrap_or(0)
    } else {
      start.ch
    },
  )
  if cm.doc.direction == "rtl" || part.level == 1 {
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
  cm : Editor,
  compute : (Range) -> (Pos, Pos),
) -> Unit {
  let ranges = cm.doc.sel.ranges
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
  run_in_op(cm, () => {
    for i = kill.length() - 1; i >= 0; i = i - 1 {
      replace_range_inner(cm.doc, [""], kill[i].0, kill[i].1, Some("+delete"))
    }
    ensure_cursor_visible(cm)
  })
}

///|
let theme_class_re : @js.RegExp = @js.RegExp::new("\\s*cm-s-\\S+", flags="g")

///|
let theme_space_re : @js.RegExp = @js.RegExp::new("(^|\\s)\\s*", flags="g")

///|
fn theme_changed(cm : Editor) -> Unit {
  cm.display.wrapper.set_class_name(
    theme_class_re.replace(cm.display.wrapper.class_name(), "") +
    theme_space_re.replace(cm.options.theme, " cm-s-"),
  )
  clear_caches(cm)
}
