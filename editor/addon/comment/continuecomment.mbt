// Continuing comments on Enter (port of addon/comment/continuecomment.js).

///|
extern "js" fn nonspace_after(ch : Int32, s : String) -> Int32 =
  #|(ch, s) => { const re = /\S/g; re.lastIndex = ch; const m = re.exec(s); return m ? m.index : -1 }

///|
extern "js" fn leading_space(s : String) -> String =
  #|(s) => s.match(/^\s*/)[0]

///|
fn is_comment_at(cm : Editor, pos : Pos) -> Bool {
  match cm.get_token_type_at(pos) {
    Some(t) => comment_word_re.matches(t)
    None => false
  }
}

///|
fn repeat_str(s : String, n : Int32) -> String {
  let b = StringBuilder()
  for _ in 0..<n {
    b.write_string(s)
  }
  b.to_string()
}

///|
fn continue_comment(cm : Editor) -> Unit raise {
  if cm.options().disable_input {
    raise @commands.Pass
  }
  let ranges = cm.list_selections()
  let mut mode : @mode.Mode? = None
  let inserts = []
  for range in ranges {
    let pos = range.head
    if !is_comment_at(cm, pos) {
      raise @commands.Pass
    }
    let mode_here = cm.get_mode_at(pos)
    let mode = match mode {
      None => {
        mode = Some(mode_here)
        mode_here
      }
      Some(m) => {
        if !physical_equal(m, mode_here) {
          raise @commands.Pass
        }
        m
      }
    }
    let mut insert : String? = None
    let mut line : String? = None
    let line_cmt = mode.line_comment
    match (mode.block_comment_start, mode.block_comment_continue) {
      (Some(block_start), Some(block_continue)) => {
        let l = cm.get_line(pos.line).unwrap_or("")
        line = Some(l)
        let block_end = mode.block_comment_end.unwrap_or("undefined")
        let end = @js.str_last_index_of(
          l,
          block_end,
          pos.ch - block_end.length(),
        )
        // 1. if this block comment ended
        // 2. if this is actually inside a line comment
        let in_line_comment = match line_cmt {
          Some(lc) => {
            let found = @js.str_last_index_of(l, lc, pos.ch - 1)
            found > -1 && is_comment_at(cm, Pos::new(pos.line, found + 1))
          }
          None => false
        }
        let found_start = if pos.ch >= block_start.length() {
          @js.str_last_index_of(l, block_start, pos.ch - block_start.length())
        } else {
          -1
        }
        let found_continue = @js.str_index_of(l, block_continue, 0)
        if (end != -1 && end == pos.ch - block_end.length()) || in_line_comment {
          // ...then don't continue it
          ()
        } else if pos.ch >= block_start.length() &&
          found_start > -1 &&
          found_start > end {
          // reuse the existing leading spaces/tabs/mixed
          // or build the correct indent using CM's tab/indent options
          if nonspace_after(0, l) >= found_start {
            insert = Some(@js.str_slice(l, 0, found_start))
          } else {
            let tab_size = cm.options().tab_size
            let found = @mode.count_column(l, end=found_start, tab_size)
            insert = Some(
              if !cm.options().indent_with_tabs {
                repeat_str(" ", found)
              } else {
                let num_tabs = found / tab_size
                repeat_str("\t", num_tabs) +
                repeat_str(" ", found - tab_size * num_tabs)
              },
            )
          }
        } else if found_continue > -1 &&
          found_continue <= pos.ch &&
          found_continue <= nonspace_after(0, l) {
          insert = Some(@js.str_slice(l, 0, found_continue))
        }
        match insert {
          Some(s) => insert = Some(s + block_continue)
          None => ()
        }
      }
      _ => ()
    }
    match line_cmt {
      Some(lc) if insert is None && continue_line_comment_enabled(cm) => {
        let l = match line {
          Some(l) => l
          None => cm.get_line(pos.line).unwrap_or("")
        }
        let found = @js.str_index_of(l, lc, 0)
        if pos.ch == 0 && found == 0 {
          // cursor at pos 0, line comment also at pos 0 => shift it down,
          // don't continue
          insert = Some("")
        } else if found > -1 && nonspace_after(0, l) >= found {
          // continue only if the line starts with an optional space + line
          // comment; don't continue if there's only space(s) after cursor or
          // the end of the line, but always continue if the next line starts
          // with a line comment too
          let mut go = nonspace_after(pos.ch, l) > -1
          if !go {
            let next = cm.get_line(pos.line + 1).unwrap_or("")
            let next_found = @js.str_index_of(next, lc, 0)
            go = next_found > -1 && nonspace_after(0, next) >= next_found
          }
          if go {
            let rest = @js.str_slice(l, found + lc.length(), l.length())
            insert = Some(@js.str_slice(l, 0, found) + lc + leading_space(rest))
          }
        }
      }
      _ => ()
    }
    match insert {
      Some(s) => inserts.push("\n" + s)
      None => raise @commands.Pass
    }
  }
  cm.operation(() => {
    for i = ranges.length() - 1; i >= 0; i = i - 1 {
      cm.replace_range(
        inserts[i],
        ranges[i].from(),
        to=ranges[i].to(),
        origin="+insert",
      )
    }
  })
}

///|
fn continue_line_comment_enabled(cm : Editor) -> Bool {
  match cm.get_option("continueComments") {
    Object(o) => !(o.get("continueLineComment") is Some(False))
    _ => true
  }
}

///|
fn init {
  @core.define_option("continueComments", Json::null(), handler=(cm, val, prev) => {
    match prev {
      Some(p) if json_truthy(p) =>
        ignore(cm.remove_key_map_named("continueComment"))
      _ => ()
    }
    if json_truthy(val) {
      let key = match val {
        String(s) => s
        Object(o) =>
          match o.get("key") {
            Some(String(k)) if k != "" => k
            _ => "Enter"
          }
        _ => "Enter"
      }
      let bindings : Map[String, @commands.KeyBinding[@core.Editor]] = Map([])
      bindings[key] = Fn(continue_comment)
      cm.add_key_map(@commands.KeyMap::new(bindings, name="continueComment"))
    }
  })
}

///|
fn json_truthy(v : Json) -> Bool {
  match v {
    Null | False => false
    Number(n, ..) => n != 0.0 && !n.is_nan()
    String(s) => s != ""
    _ => true
  }
}
