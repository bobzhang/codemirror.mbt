// Commands are parameter-less actions that can be performed on an editor,
// mostly used for keybindings.

///|
/// The browser editor's named commands.
let commands : CommandTable[Editor] = CommandTable::new()

///|
/// Install a function consulted before the built-in command table (used by
/// the JavaScript API so that commands defined from JS take effect).
pub fn set_command_resolver(f : (String) -> Command[Editor]?) -> Unit {
  commands.set_resolver(f)
}

///|
fn find_command(name : String) -> Command[Editor]? {
  commands.find(name)
}

///|
/// Define (or override) a named command.
pub fn define_command(name : String, f : Command[Editor]) -> Unit {
  commands.set(name, f)
}

///|
pub fn get_command(name : String) -> Command[Editor]? {
  commands.get(name)
}

///|
pub fn command_names() -> Array[String] {
  commands.names()
}

///|
fn line_start(host : &CommandHost, line_n : Int32) -> Pos {
  let line = get_line(host.doc(), line_n)
  let visual = visual_line(line)
  let line_n = if !physical_equal(visual, line) {
    line_no_(visual)
  } else {
    line_n
  }
  end_of_line(true, host, visual, line_n, 1)
}

///|
fn line_end(host : &CommandHost, line_n : Int32) -> Pos {
  let line = get_line(host.doc(), line_n)
  let visual = visual_line_end(line)
  let line_n = if !physical_equal(visual, line) {
    line_no_(visual)
  } else {
    line_n
  }
  end_of_line(true, host, line, line_n, -1)
}

///|
fn line_start_smart(host : &CommandHost, pos : Pos) -> Pos {
  let doc = host.doc()
  let start = line_start(host, pos.line)
  let line = get_line(doc, start.line)
  let order = get_order(line, doc.direction)
  match order {
    Parts(o) if o[0].level != 0 => start
    _ => {
      let first_non_ws = imax(start.ch, @commands.first_non_space(line.text))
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
/// Install CodeMirror's built-in commands into a host's command table.
///
/// The host's document must be attached to a `DocHost` that reports the same
/// Shift state as `CommandHost::shift_held`: motion commands extend the
/// selection through the document (`Doc::extend_selection`), which reads
/// Shift from its host.
pub fn[H : CommandHost] install_builtin_commands(
  table : CommandTable[H],
) -> Unit {
  let define_command = (name : String, f : Command[H]) => table.set(name, f)
  define_command("selectAll", cm => {
    let doc = cm.doc()
    doc.set_selection(
      Pos::new(doc.first_line(), 0),
      head=line_end_pos(doc, doc.last_line()),
      scroll=false,
    )
  })
  define_command("singleSelection", cm => {
    let doc = cm.doc()
    doc.set_selection(
      doc.get_cursor(which="anchor"),
      head=doc.get_cursor(which="head"),
      scroll=false,
    )
  })
  define_command("killLine", cm => {
    delete_near_selection(cm, range => {
      if range.empty() {
        let len = get_line(cm.doc(), range.head.line).text.length()
        if range.head.ch == len && range.head.line < cm.doc().last_line() {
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
        clip_pos(cm.doc(), Pos::new(range.to().line + 1, 0)),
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
      let top = cm.char_box(range.head).top + 5.0
      let left_pos = cm.hit_test(0.0, top)
      (left_pos, range.from())
    })
  })
  define_command("delWrappedLineRight", cm => {
    delete_near_selection(cm, range => {
      let top = cm.char_box(range.head).top + 5.0
      let right_pos = CommandHost::hit_test(cm, cm.line_right_edge(), top)
      (range.from(), right_pos)
    })
  })
  define_command("undo", cm => cm.doc().undo())
  define_command("redo", cm => cm.doc().redo())
  define_command("undoSelection", cm => cm.doc().undo_selection())
  define_command("redoSelection", cm => cm.doc().redo_selection())
  define_command("goDocStart", cm => {
    cm.doc().extend_selection(Pos::new(cm.doc().first_line(), 0))
  })
  define_command("goDocEnd", cm => {
    cm.doc().extend_selection(line_end_pos(cm.doc(), cm.doc().last_line()))
  })
  define_command("goLineStart", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => line_start(cm, range.head.line),
      origin="+move",
      bias=1,
    )
  })
  define_command("goLineStartSmart", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => line_start_smart(cm, range.head),
      origin="+move",
      bias=1,
    )
  })
  define_command("goLineEnd", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => line_end(cm, range.head.line),
      origin="+move",
      bias=-1,
    )
  })
  define_command("goLineRight", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => {
        let top = cm.cursor_box(range.head).top + 5.0
        cm.hit_test(cm.line_right_edge(), top)
      },
      origin="+move",
    )
  })
  define_command("goLineLeft", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => {
        let top = cm.cursor_box(range.head).top + 5.0
        cm.hit_test(0.0, top)
      },
      origin="+move",
    )
  })
  define_command("goLineLeftSmart", cm => {
    cm
    .doc()
    .extend_selections_by(
      range => {
        let top = cm.cursor_box(range.head).top + 5.0
        let pos = cm.hit_test(0.0, top)
        if pos.ch <
          @commands.first_non_space(cm.doc().get_line(pos.line).unwrap_or("")) {
          line_start_smart(cm, range.head)
        } else {
          pos
        }
      },
      origin="+move",
    )
  })
  define_command("goLineUp", cm => move_v(cm, -1, "line"))
  define_command("goLineDown", cm => move_v(cm, 1, "line"))
  define_command("goPageUp", cm => move_v(cm, -1, "page"))
  define_command("goPageDown", cm => move_v(cm, 1, "page"))
  define_command("goCharLeft", cm => move_h(cm, -1, "char"))
  define_command("goCharRight", cm => move_h(cm, 1, "char"))
  define_command("goColumnLeft", cm => move_h(cm, -1, "column"))
  define_command("goColumnRight", cm => move_h(cm, 1, "column"))
  define_command("goWordLeft", cm => move_h(cm, -1, "word"))
  define_command("goGroupRight", cm => move_h(cm, 1, "group"))
  define_command("goGroupLeft", cm => move_h(cm, -1, "group"))
  define_command("goWordRight", cm => move_h(cm, 1, "word"))
  define_command("delCharBefore", cm => delete_h(cm, -1, "codepoint"))
  define_command("delCharAfter", cm => delete_h(cm, 1, "char"))
  define_command("delWordBefore", cm => delete_h(cm, -1, "word"))
  define_command("delWordAfter", cm => delete_h(cm, 1, "word"))
  define_command("delGroupBefore", cm => delete_h(cm, -1, "group"))
  define_command("delGroupAfter", cm => delete_h(cm, 1, "group"))
  define_command("indentAuto", cm => cm.indent_selection(Smart))
  define_command("indentMore", cm => cm.indent_selection(Add))
  define_command("indentLess", cm => cm.indent_selection(Subtract))
  define_command("insertTab", cm => cm.doc().replace_selection("\t"))
  define_command("insertSoftTab", cm => {
    let spaces = []
    let tab_size = cm.tab_size()
    for r in cm.doc().list_selections() {
      let pos = r.from()
      let col = @mode.count_column(
        cm.doc().get_line(pos.line).unwrap_or(""),
        end=pos.ch,
        tab_size,
      )
      spaces.push(@mode.space_str(tab_size - col % tab_size))
    }
    cm.doc().replace_selections(spaces)
  })
  define_command("defaultTab", cm => {
    if cm.doc().something_selected() {
      cm.indent_selection(Add)
    } else {
      // Through this table, so that an override of insertTab here (or its
      // resolver) applies.
      match table.find("insertTab") {
        Some(f) => f(cm)
        None => ()
      }
    }
  })
  // Swap the two chars left and right of each selection's head. Move cursor
  // behind the two swapped characters afterwards.
  define_command("transposeChars", cm => {
    cm.run_op(() => {
      let ranges = cm.doc().list_selections()
      let new_sel = []
      for r in ranges {
        if !r.empty() {
          continue
        }
        let mut cur = r.head
        let line = get_line(cm.doc(), cur.line).text
        if line != "" {
          if cur.ch == line.length() {
            cur = Pos::new(cur.line, cur.ch - 1)
          }
          if cur.ch > 0 {
            cur = Pos::new(cur.line, cur.ch + 1)
            cm
            .doc()
            .replace_range(
              char_at(line, cur.ch - 1) + char_at(line, cur.ch - 2),
              Pos::new(cur.line, cur.ch - 2),
              to=cur,
              origin="+transpose",
            )
          } else if cur.line > cm.doc().first {
            let prev = get_line(cm.doc(), cur.line - 1).text
            if prev != "" {
              cur = Pos::new(cur.line, 1)
              cm
              .doc()
              .replace_range(
                char_at(line, 0) +
                cm.doc().line_separator() +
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
      cm.doc().set_selections(new_sel)
    })
  })
  define_command("newlineAndIndent", cm => {
    cm.run_op(() => {
      let sels = cm.doc().list_selections()
      for i = sels.length() - 1; i >= 0; i = i - 1 {
        cm
        .doc()
        .replace_range(
          cm.doc().line_separator(),
          sels[i].anchor,
          to=sels[i].head,
          origin="+input",
        )
      }
      let sels = cm.doc().list_selections()
      for s in sels {
        cm.indent_line(s.from().line, true)
      }
      cm.ensure_cursor_visible()
    })
  })
  define_command("openLine", cm => {
    cm.doc().replace_selection("\n", collapse="start")
  })
  define_command("toggleOverwrite", cm => cm.toggle_overwrite())
}
