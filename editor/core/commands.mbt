// Commands are parameter-less actions that can be performed on an editor,
// mostly used for keybindings.

///|
let commands : Map[String, Command] = Map([])

///|
let command_resolver : Ref[((String) -> Command?)?] = { val: None, }

///|
/// Install a function consulted before the built-in command table (used by
/// the JavaScript API so that commands defined from JS take effect).
pub fn set_command_resolver(f : (String) -> Command?) -> Unit {
  command_resolver.val = Some(f)
}

///|
fn find_command(name : String) -> Command? {
  match command_resolver.val {
    Some(r) =>
      match r(name) {
        Some(c) => return Some(c)
        None => ()
      }
    None => ()
  }
  commands.get(name)
}

///|
/// Define (or override) a named command.
pub fn define_command(name : String, f : Command) -> Unit {
  commands[name] = f
}

///|
pub fn get_command(name : String) -> Command? {
  commands.get(name)
}

///|
pub fn command_names() -> Array[String] {
  commands.keys().collect()
}

///|
fn line_start(cm : Editor, line_n : Int32) -> Pos {
  let line = get_line(cm.doc, line_n)
  let visual = visual_line(line)
  let line_n = if !physical_equal(visual, line) {
    line_no_(visual)
  } else {
    line_n
  }
  end_of_line(true, cm, visual, line_n, 1)
}

///|
fn line_end(cm : Editor, line_n : Int32) -> Pos {
  let line = get_line(cm.doc, line_n)
  let visual = visual_line_end(line)
  let line_n = if !physical_equal(visual, line) {
    line_no_(visual)
  } else {
    line_n
  }
  end_of_line(true, cm, line, line_n, -1)
}

///|
fn line_start_smart(cm : Editor, pos : Pos) -> Pos {
  let start = line_start(cm, pos.line)
  let line = get_line(cm.doc, start.line)
  let order = get_order(line, cm.doc.direction)
  match order {
    Parts(o) if o[0].level != 0 => start
    _ => {
      let first_non_ws = imax(start.ch, non_ws_re.search(line.text))
      let in_ws = pos.line == start.line &&
        pos.ch <= first_non_ws &&
        pos.ch != 0
      Pos::new(
        start.line,
        if in_ws {
          0
        } else {
          first_non_ws
        },
        sticky?=start.sticky,
      )
    }
  }
}

///|
fn init_commands() -> Unit {
  define_command("selectAll", cm => select_all(cm))
  define_command("singleSelection", cm => {
    cm.set_selection(
      cm.doc.get_cursor(which="anchor"),
      head=cm.doc.get_cursor(which="head"),
      scroll=false,
    )
  })
  define_command("killLine", cm => {
    delete_near_selection(cm, range => {
      if range.empty() {
        let len = get_line(cm.doc, range.head.line).text.length()
        if range.head.ch == len && range.head.line < cm.doc.last_line() {
          (range.head, Pos::new(range.head.line + 1, 0))
        } else {
          (range.head, Pos::new(range.head.line, len))
        }
      } else {
        (range.from(), range.to())
      }
    })
  })
  define_command("deleteLine", cm => {
    delete_near_selection(cm, range => {
      (
        Pos::new(range.from().line, 0),
        clip_pos(cm.doc, Pos::new(range.to().line + 1, 0)),
      )
    })
  })
  define_command("delLineLeft", cm => {
    delete_near_selection(cm, range => {
      (Pos::new(range.from().line, 0), range.from())
    })
  })
  define_command("delWrappedLineLeft", cm => {
    delete_near_selection(cm, range => {
      let top = cm.char_coords(range.head, mode="div").top + 5.0
      let left_pos = cm.coords_char(0.0, top, mode="div")
      (left_pos, range.from())
    })
  })
  define_command("delWrappedLineRight", cm => {
    delete_near_selection(cm, range => {
      let top = cm.char_coords(range.head, mode="div").top + 5.0
      let right_pos = cm.coords_char(
        cm.display.line_div.offset_width() + 100.0,
        top,
        mode="div",
      )
      (range.from(), right_pos)
    })
  })
  define_command("undo", cm => cm.doc.undo())
  define_command("redo", cm => cm.doc.redo())
  define_command("undoSelection", cm => cm.doc.undo_selection())
  define_command("redoSelection", cm => cm.doc.redo_selection())
  define_command("goDocStart", cm => {
    cm.doc.extend_selection(Pos::new(cm.doc.first_line(), 0))
  })
  define_command("goDocEnd", cm => {
    cm.doc.extend_selection(line_end_pos(cm.doc, cm.doc.last_line()))
  })
  define_command("goLineStart", cm => {
    cm.extend_selections_by(
      range => line_start(cm, range.head.line),
      origin="+move",
      bias=1,
    )
  })
  define_command("goLineStartSmart", cm => {
    cm.extend_selections_by(
      range => line_start_smart(cm, range.head),
      origin="+move",
      bias=1,
    )
  })
  define_command("goLineEnd", cm => {
    cm.extend_selections_by(
      range => line_end(cm, range.head.line),
      origin="+move",
      bias=-1,
    )
  })
  define_command("goLineRight", cm => {
    cm.extend_selections_by(
      range => {
        let top = cm.cursor_coords(pos=range.head, mode="div").top + 5.0
        cm.coords_char(
          cm.display.line_div.offset_width() + 100.0,
          top,
          mode="div",
        )
      },
      origin="+move",
    )
  })
  define_command("goLineLeft", cm => {
    cm.extend_selections_by(
      range => {
        let top = cm.cursor_coords(pos=range.head, mode="div").top + 5.0
        cm.coords_char(0.0, top, mode="div")
      },
      origin="+move",
    )
  })
  define_command("goLineLeftSmart", cm => {
    cm.extend_selections_by(
      range => {
        let top = cm.cursor_coords(pos=range.head, mode="div").top + 5.0
        let pos = cm.coords_char(0.0, top, mode="div")
        if pos.ch < non_ws_re.search(cm.doc.get_line(pos.line).unwrap_or("")) {
          line_start_smart(cm, range.head)
        } else {
          pos
        }
      },
      origin="+move",
    )
  })
  define_command("goLineUp", cm => cm.move_v(-1, "line"))
  define_command("goLineDown", cm => cm.move_v(1, "line"))
  define_command("goPageUp", cm => cm.move_v(-1, "page"))
  define_command("goPageDown", cm => cm.move_v(1, "page"))
  define_command("goCharLeft", cm => cm.move_h(-1, "char"))
  define_command("goCharRight", cm => cm.move_h(1, "char"))
  define_command("goColumnLeft", cm => cm.move_h(-1, "column"))
  define_command("goColumnRight", cm => cm.move_h(1, "column"))
  define_command("goWordLeft", cm => cm.move_h(-1, "word"))
  define_command("goGroupRight", cm => cm.move_h(1, "group"))
  define_command("goGroupLeft", cm => cm.move_h(-1, "group"))
  define_command("goWordRight", cm => cm.move_h(1, "word"))
  define_command("delCharBefore", cm => cm.delete_h(-1, "codepoint"))
  define_command("delCharAfter", cm => cm.delete_h(1, "char"))
  define_command("delWordBefore", cm => cm.delete_h(-1, "word"))
  define_command("delWordAfter", cm => cm.delete_h(1, "word"))
  define_command("delGroupBefore", cm => cm.delete_h(-1, "group"))
  define_command("delGroupAfter", cm => cm.delete_h(1, "group"))
  define_command("indentAuto", cm => cm.indent_selection("smart"))
  define_command("indentMore", cm => cm.indent_selection("add"))
  define_command("indentLess", cm => cm.indent_selection("subtract"))
  define_command("insertTab", cm => cm.doc.replace_selection("\t"))
  define_command("insertSoftTab", cm => {
    let spaces = []
    let tab_size = cm.options.tab_size
    for r in cm.doc.list_selections() {
      let pos = r.from()
      let col = @mode.count_column(
        cm.doc.get_line(pos.line).unwrap_or(""),
        end=pos.ch,
        tab_size,
      )
      spaces.push(@mode.space_str(tab_size - col % tab_size))
    }
    cm.doc.replace_selections(spaces)
  })
  define_command("defaultTab", cm => {
    if cm.doc.something_selected() {
      cm.indent_selection("add")
    } else {
      cm.exec_command("insertTab")
    }
  })
  // Swap the two chars left and right of each selection's head. Move cursor
  // behind the two swapped characters afterwards.
  define_command("transposeChars", cm => {
    run_in_op(cm, () => {
      let ranges = cm.doc.list_selections()
      let new_sel = []
      for r in ranges {
        if !r.empty() {
          continue
        }
        let mut cur = r.head
        let line = get_line(cm.doc, cur.line).text
        if line != "" {
          if cur.ch == line.length() {
            cur = Pos::new(cur.line, cur.ch - 1)
          }
          if cur.ch > 0 {
            cur = Pos::new(cur.line, cur.ch + 1)
            cm.doc.replace_range(
              char_at(line, cur.ch - 1) + char_at(line, cur.ch - 2),
              Pos::new(cur.line, cur.ch - 2),
              to=cur,
              origin="+transpose",
            )
          } else if cur.line > cm.doc.first {
            let prev = get_line(cm.doc, cur.line - 1).text
            if prev != "" {
              cur = Pos::new(cur.line, 1)
              cm.doc.replace_range(
                char_at(line, 0) +
                cm.doc.line_separator() +
                char_at(prev, prev.length() - 1),
                Pos::new(cur.line - 1, prev.length() - 1),
                to=cur,
                origin="+transpose",
              )
            }
          }
        }
        new_sel.push(Range::new(cur, cur))
      }
      cm.doc.set_selections(new_sel)
    })
  })
  define_command("newlineAndIndent", cm => {
    run_in_op(cm, () => {
      let sels = cm.doc.list_selections()
      for i = sels.length() - 1; i >= 0; i = i - 1 {
        cm.doc.replace_range(
          cm.doc.line_separator(),
          sels[i].anchor,
          to=sels[i].head,
          origin="+input",
        )
      }
      let sels = cm.doc.list_selections()
      for s in sels {
        cm.indent_line(s.from().line, aggressive=true)
      }
      ensure_cursor_visible(cm)
    })
  })
  define_command("openLine", cm => {
    cm.doc.replace_selection("\n", collapse="start")
  })
  define_command("toggleOverwrite", cm => cm.toggle_overwrite())
}
