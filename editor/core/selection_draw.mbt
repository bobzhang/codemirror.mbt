// Drawing the selection and cursors.

///|
fn update_selection(cm : Editor) -> Unit {
  cm.display.input.show_selection(cm.display.input.prepare_selection(), false)
}

///|
fn prepare_selection_default(
  cm : Editor,
  primary~ : Bool = true,
) -> PreparedSelection {
  let doc = cm.doc
  let cur_fragment = @js.create_fragment(@js.document())
  let sel_fragment = @js.create_fragment(@js.document())
  let custom_cursor = cm.options.custom_cursor
  let primary = if custom_cursor is Some(_) { true } else { primary }
  for i, range in doc.sel.ranges {
    if !primary && i == doc.sel.prim_index {
      continue
    }
    if range.from().line >= cm.display.view_to ||
      range.to().line < cm.display.view_from {
      continue
    }
    let collapsed = range.empty()
    match custom_cursor {
      Some(cc) =>
        match cc(cm, range) {
          Some(head) => draw_selection_cursor(cm, head, cur_fragment)
          None => ()
        }
      None =>
        if collapsed || cm.options.show_cursor_when_selecting {
          draw_selection_cursor(cm, range.head, cur_fragment)
        }
    }
    if !collapsed {
      draw_selection_range(cm, range, sel_fragment)
    }
  }
  {
    cursors: cur_fragment,
    selection: sel_fragment,
    te_top: None,
    te_left: None,
    focus: false,
  }
}

///|
let fat_cursor_re : @js.RegExp = @js.RegExp::new("\\bcm-fat-cursor\\b")

///|
/// Draws a cursor for the given range.
fn draw_selection_cursor(cm : Editor, head : Pos, output : @js.Node) -> Unit {
  let pos = cursor_coords(
    cm,
    head,
    "div",
    var_height=!cm.options.single_cursor_height_per_line,
  )
  let cursor = output.append_child(
    elt("div", text="\u{a0}", class_name="CodeMirror-cursor"),
  )
  cursor.set_style("left", px(pos.left))
  cursor.set_style("top", px(pos.top))
  cursor.set_style(
    "height",
    px(dmax(0.0, pos.bottom - pos.top) * cm.options.cursor_height),
  )
  if fat_cursor_re.matches(cm.display.wrapper.class_name()) {
    let char_pos = char_coords(cm, head, "div")
    let width = char_pos.right - char_pos.left
    cursor.set_style(
      "width",
      px(if width > 0.0 { width } else { cm.default_char_width() }),
    )
  }
  match pos.other {
    Some(other) => {
      // Secondary cursor, shown when on a 'jump' in bi-directional text
      let other_cursor = output.append_child(
        elt(
          "div",
          text="\u{a0}",
          class_name="CodeMirror-cursor CodeMirror-secondarycursor",
        ),
      )
      other_cursor.set_style("display", "")
      other_cursor.set_style("left", px(other.left))
      other_cursor.set_style("top", px(other.top))
      other_cursor.set_style("height", px((other.bottom - other.top) * 0.85))
    }
    None => ()
  }
}

///|
fn cmp_coords(a : Coords, b : Coords) -> Double {
  let d = a.top - b.top
  if d != 0.0 {
    d
  } else {
    a.left - b.left
  }
}

///|
/// Draws the given range as a highlighted selection.
fn draw_selection_range(cm : Editor, range : Range, output : @js.Node) -> Unit {
  let display = cm.display
  let doc = cm.doc
  let fragment = @js.create_fragment(@js.document())
  let padding = padding_h(cm.display)
  let left_side = padding.0
  let right_side = dmax(
      display.sizer_width.unwrap_or(0.0),
      display_width(cm) - display.sizer.offset_left(),
    ) -
    padding.1
  let doc_ltr = doc.direction == "ltr"
  let add = (left : Double, top : Double, width : Double?, bottom : Double) => {
    let top = if top < 0.0 { 0.0 } else { top }
    let top = math_round(top)
    let bottom = math_round(bottom)
    ignore(
      fragment.append_child(
        elt(
          "div",
          class_name="CodeMirror-selected",
          style="position: absolute; left: " +
            px(left) +
            "; top: " +
            px(top) +
            "; width: " +
            px(
              match width {
                Some(w) => w
                None => right_side - left
              },
            ) +
            "; height: " +
            px(bottom - top),
        ),
      ),
    )
  }
  let draw_for_line = (line : Int32, from_arg : Int32?, to_arg : Int32?) => {
    let line_obj = get_line(doc, line)
    let line_len = line_obj.text.length()
    let mut start : Coords? = None
    let mut end : Coords? = None
    let coords = (ch : Int32, bias : String) => {
      char_coords(cm, Pos::new(line, ch), "div", line_obj~, bias~)
    }
    let wrap_x = (pos : Int32, dir : String, side : String) => {
      let (ext_begin, ext_end) = wrapped_line_extent_char(
        cm,
        line_obj,
        None,
        pos,
      )
      let prop_left = (dir == "ltr") == (side == "after")
      let ch = if side == "after" {
        ext_begin
      } else {
        ext_end -
        (if space_char_re.matches(char_at(line_obj.text, ext_end - 1)) {
          2
        } else {
          1
        })
      }
      let c = coords(ch, if prop_left { "left" } else { "right" })
      if prop_left {
        c.left
      } else {
        c.right
      }
    }
    let order = get_order(line_obj, doc.direction)
    let order_len = match order {
      Parts(p) => p.length()
      _ => 0
    }
    @model.iterate_bidi_sections(
      order,
      from_arg.unwrap_or(0),
      to_arg.unwrap_or(line_len),
      (from, to, dir, i) => {
        let ltr = dir == "ltr"
        let from_pos = coords(from, if ltr { "left" } else { "right" })
        let to_pos = coords(to - 1, if ltr { "right" } else { "left" })
        let open_start = from_arg is None && from == 0
        let open_end = to_arg is None && to == line_len
        let first = i == 0
        let last = order_len == 0 || i == order_len - 1
        if to_pos.top - from_pos.top <= 3.0 {
          // Single line
          let open_left = (if doc_ltr { open_start } else { open_end }) && first
          let open_right = (if doc_ltr { open_end } else { open_start }) && last
          let left = if open_left {
            left_side
          } else {
            (if ltr { from_pos } else { to_pos }).left
          }
          let right = if open_right {
            right_side
          } else {
            (if ltr { to_pos } else { from_pos }).right
          }
          add(left, from_pos.top, Some(right - left), from_pos.bottom)
        } else {
          // Multiple lines
          let (top_left, top_right, bot_left, bot_right) = if ltr {
            (
              if doc_ltr && open_start && first {
                left_side
              } else {
                from_pos.left
              },
              if doc_ltr {
                right_side
              } else {
                wrap_x(from, dir, "before")
              },
              if doc_ltr {
                left_side
              } else {
                wrap_x(to, dir, "after")
              },
              if doc_ltr && open_end && last {
                right_side
              } else {
                to_pos.right
              },
            )
          } else {
            (
              if !doc_ltr {
                left_side
              } else {
                wrap_x(from, dir, "before")
              },
              if !doc_ltr && open_start && first {
                right_side
              } else {
                from_pos.right
              },
              if !doc_ltr && open_end && last {
                left_side
              } else {
                to_pos.left
              },
              if !doc_ltr {
                right_side
              } else {
                wrap_x(to, dir, "after")
              },
            )
          }
          add(
            top_left,
            from_pos.top,
            Some(top_right - top_left),
            from_pos.bottom,
          )
          if from_pos.bottom < to_pos.top {
            add(left_side, from_pos.bottom, None, to_pos.top)
          }
          add(bot_left, to_pos.top, Some(bot_right - bot_left), to_pos.bottom)
        }
        match start {
          None => start = Some(from_pos)
          Some(s) => if cmp_coords(from_pos, s) < 0.0 { start = Some(from_pos) }
        }
        if cmp_coords(to_pos, start.unwrap()) < 0.0 {
          start = Some(to_pos)
        }
        match end {
          None => end = Some(from_pos)
          Some(e) => if cmp_coords(from_pos, e) < 0.0 { end = Some(from_pos) }
        }
        if cmp_coords(to_pos, end.unwrap()) < 0.0 {
          end = Some(to_pos)
        }
      },
    )
    (start.unwrap(), end.unwrap())
  }
  let s_from = range.from()
  let s_to = range.to()
  if s_from.line == s_to.line {
    ignore(draw_for_line(s_from.line, Some(s_from.ch), Some(s_to.ch)))
  } else {
    let from_line = get_line(doc, s_from.line)
    let to_line = get_line(doc, s_to.line)
    let single_v_line = physical_equal(
      visual_line(from_line),
      visual_line(to_line),
    )
    let left_end = draw_for_line(
        s_from.line,
        Some(s_from.ch),
        if single_v_line {
          Some(from_line.text.length() + 1)
        } else {
          None
        },
      ).1
    let right_start = draw_for_line(
        s_to.line,
        if single_v_line {
          Some(0)
        } else {
          None
        },
        Some(s_to.ch),
      ).0
    if single_v_line {
      if left_end.top < right_start.top - 2.0 {
        add(left_end.right, left_end.top, None, left_end.bottom)
        add(
          left_side,
          right_start.top,
          Some(right_start.left),
          right_start.bottom,
        )
      } else {
        add(
          left_end.right,
          left_end.top,
          Some(right_start.left - left_end.right),
          left_end.bottom,
        )
      }
    }
    if left_end.bottom < right_start.top {
      add(left_side, left_end.bottom, None, right_start.top)
    }
  }
  ignore(output.append_child(fragment))
}

///|
/// Cursor-blinking.
fn restart_blink(cm : Editor) -> Unit {
  if !cm.state.focused {
    return
  }
  let display = cm.display
  @js.clear_interval(display.blinker)
  let mut on = true
  display.cursor_div.set_style("visibility", "")
  if cm.options.cursor_blink_rate > 0 {
    display.blinker = @js.set_interval(
      () => {
        if !cm.has_focus() {
          on_blur(cm, None)
        }
        on = !on
        display.cursor_div.set_style(
          "visibility",
          if on {
            ""
          } else {
            "hidden"
          },
        )
      },
      cm.options.cursor_blink_rate,
    )
  } else if cm.options.cursor_blink_rate < 0 {
    display.cursor_div.set_style("visibility", "hidden")
  }
}
