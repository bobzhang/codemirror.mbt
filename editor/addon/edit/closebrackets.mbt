// Auto-closing brackets and quotes (port of addon/edit/closebrackets.js).

///|
fn default_option(name : String) -> String {
  match name {
    "pairs" => "()[]{}''\"\""
    "closeBefore" => ")]}'\":;>"
    "triples" => ""
    "explode" => "[]{}"
    _ => ""
  }
}

///|
/// A configuration value: a string (the pairs) or an object.
fn get_option(conf : Json, name : String) -> String {
  match conf {
    String(s) if name == "pairs" => s
    Object(o) =>
      match o.get(name) {
        Some(String(s)) => s
        Some(Null) | None => default_option(name)
        Some(v) => v.stringify()
      }
    _ => default_option(name)
  }
}

///|
/// The key map shared by all editors with the option on (keys for further
/// characters are added as configurations need them).
let close_brackets_keymap : @commands.KeyMap[@core.Editor] = @commands.KeyMap::new({
    "Backspace": Fn(cm => handle_backspace(cm)),
    "Enter": Fn(cm => handle_enter(cm)),
  },
)

///|
fn ensure_bound(chars : String) -> Unit {
  let bindings = close_brackets_keymap.bindings()
  for i in 0..<chars.length() {
    let ch = char_at(chars, i)
    let key = "'" + ch + "'"
    if !bindings.contains(key) {
      bindings[key] = Fn(cm => handle_char(cm, ch))
    }
  }
}

///|
let close_brackets_key : String = "closeBrackets"

///|
fn get_config(cm : Editor) -> Json? {
  let deflt : Json = match cm.state().ext().get(close_brackets_key) {
    Some(v) => v.unsafe_cast()
    None => return None
  }
  match deflt {
    Null | False => return None
    Object(o) if json_truthy(o.get("override")) => return Some(deflt)
    _ => ()
  }
  let mode = cm.get_mode_at(cm.get_cursor())
  match mode.get_prop("closeBrackets") {
    Some(c) if json_truthy(Some(c)) => Some(c)
    _ => Some(deflt)
  }
}

///|
fn input_disabled(cm : Editor) -> Bool {
  json_truthy(Some(cm.get_option("disableInput")))
}

///|
fn chars_around(cm : Editor, pos : Pos) -> String? {
  let s = cm.get_range(
    Pos::new(pos.line, pos.ch - 1),
    Pos::new(pos.line, pos.ch + 1),
  )
  if s.length() == 2 {
    Some(s)
  } else {
    None
  }
}

///|
/// Whether `around` is one of the pairs (at an even index of `pairs`).
fn is_pair(pairs : String, around : String?) -> Bool {
  match around {
    Some(a) => @js.str_index_of(pairs, a, 0) % 2 == 0
    None => false
  }
}

///|
fn handle_backspace(cm : Editor) -> Unit raise {
  guard get_config(cm) is Some(conf) else { raise @commands.Pass }
  if input_disabled(cm) {
    raise @commands.Pass
  }
  let pairs = get_option(conf, "pairs")
  let ranges = cm.list_selections()
  for r in ranges {
    if !r.empty() || !is_pair(pairs, chars_around(cm, r.head())) {
      raise @commands.Pass
    }
  }
  for i = ranges.length() - 1; i >= 0; i = i - 1 {
    let cur = ranges[i].head()
    cm.replace_range(
      "",
      Pos::new(cur.line, cur.ch - 1),
      to=Pos::new(cur.line, cur.ch + 1),
      origin="+delete",
    )
  }
}

///|
/// The default indentation direction of `indentLine(n, null, true)`.
fn default_indent_dir(cm : Editor) -> @model.IndentHow {
  if json_truthy(Some(cm.get_option("smartIndent"))) {
    Smart
  } else {
    Prev
  }
}

///|
fn handle_enter(cm : Editor) -> Unit raise {
  let explode = match get_config(cm) {
    Some(conf) => get_option(conf, "explode")
    None => ""
  }
  if explode == "" || input_disabled(cm) {
    raise @commands.Pass
  }
  for r in cm.list_selections() {
    if !r.empty() || !is_pair(explode, chars_around(cm, r.head())) {
      raise @commands.Pass
    }
  }
  cm.operation(() => {
    let sep = cm.get_doc().line_separator()
    let linesep = if sep == "" { "\n" } else { sep }
    cm.replace_selection(linesep + linesep)
    move_sel(cm, -1)
    for r in cm.list_selections() {
      let line = r.head().line
      let dir = default_indent_dir(cm)
      cm.indent_line(line, dir~, aggressive=true)
      cm.indent_line(line + 1, dir~, aggressive=true)
    }
  })
}

///|
fn move_sel(cm : Editor, dir : Int32) -> Unit {
  let new_ranges = []
  let ranges = cm.list_selections()
  let primary = cm.get_doc().selection().prim_index()
  for range in ranges {
    let head = range.head()
    let pos = if head.ch != 0 || dir > 0 {
      Pos::new(head.line, head.ch + dir)
    } else {
      Pos::new(head.line - 1, 1 << 30)
    }
    new_ranges.push(@selection.Range::new(pos, pos))
  }
  cm.set_selections(new_ranges, primary~)
}

///|
fn contract_selection(sel : @selection.Range) -> @selection.Range {
  let inverted = @selection.cmp(sel.anchor(), sel.head()) > 0
  @selection.Range::new(
    Pos::new(
      sel.anchor().line,
      sel.anchor().ch + (if inverted { -1 } else { 1 }),
    ),
    Pos::new(sel.head().line, sel.head().ch + (if inverted { 1 } else { -1 })),
  )
}

///|
let string_type_re : RegExp = RegExp::new("\\bstring")

///|
let space_re : RegExp = RegExp::new("\\s")

///|
fn string_starts_after(cm : Editor, pos : Pos) -> Bool {
  let token = cm.get_token_at(Pos::new(pos.line, pos.ch + 1))
  string_type_re.matches(token.type_.unwrap_or("null")) &&
  token.start == pos.ch &&
  (
    pos.ch == 0 ||
    !string_type_re.matches(cm.get_token_type_at(pos).unwrap_or("null"))
  )
}

///|
fn handle_char(cm : Editor, ch : String) -> Unit raise {
  guard get_config(cm) is Some(conf) else { raise @commands.Pass }
  if input_disabled(cm) {
    raise @commands.Pass
  }
  let pairs = get_option(conf, "pairs")
  let pos = @js.str_index_of(pairs, ch, 0)
  if pos == -1 {
    raise @commands.Pass
  }
  let close_before = get_option(conf, "closeBefore")
  let triples = get_option(conf, "triples")
  let identical = char_at(pairs, pos + 1) == ch
  let ranges = cm.list_selections()
  let opening = pos % 2 == 0
  let mut type_ : String? = None
  for range in ranges {
    let cur = range.head()
    let next = cm.get_range(cur, Pos::new(cur.line, cur.ch + 1))
    let cur_type = if opening && !range.empty() {
      "surround"
    } else if (identical || !opening) && next == ch {
      if identical && string_starts_after(cm, cur) {
        "both"
      } else if @js.str_index_of(triples, ch, 0) >= 0 &&
        cm.get_range(cur, Pos::new(cur.line, cur.ch + 3)) == ch + ch + ch {
        "skipThree"
      } else {
        "skip"
      }
    } else if identical &&
      cur.ch > 1 &&
      @js.str_index_of(triples, ch, 0) >= 0 &&
      cm.get_range(Pos::new(cur.line, cur.ch - 2), cur) == ch + ch {
      if cur.ch > 2 &&
        string_type_re.matches(
          cm.get_token_type_at(Pos::new(cur.line, cur.ch - 2)).unwrap_or("null"),
        ) {
        raise @commands.Pass
      }
      "addFour"
    } else if identical {
      let prev = if cur.ch == 0 {
        " "
      } else {
        cm.get_range(Pos::new(cur.line, cur.ch - 1), cur)
      }
      if !@core.is_word_char(next) && prev != ch && !@core.is_word_char(prev) {
        "both"
      } else {
        raise @commands.Pass
      }
    } else if opening &&
      (
        next.length() == 0 ||
        space_re.matches(next) ||
        @js.str_index_of(close_before, next, 0) > -1
      ) {
      "both"
    } else {
      raise @commands.Pass
    }
    match type_ {
      None => type_ = Some(cur_type)
      Some(t) => if t != cur_type { raise @commands.Pass }
    }
  }
  let left = if pos % 2 != 0 { char_at(pairs, pos - 1) } else { ch }
  let right = if pos % 2 != 0 { ch } else { char_at(pairs, pos + 1) }
  cm.operation(() => {
    match type_ {
      Some("skip") => move_sel(cm, 1)
      Some("skipThree") => move_sel(cm, 3)
      Some("surround") => {
        let sels = cm.get_selections().map(s => left + s + right)
        cm.replace_selections(sels, collapse="around")
        let sels = cm.list_selections().map(contract_selection)
        cm.set_selections(sels)
      }
      Some("both") => {
        cm.replace_selection(left + right)
        cm.trigger_electric(left + right)
        move_sel(cm, -1)
      }
      Some("addFour") => {
        cm.replace_selection(left + left + left + left, collapse="before")
        move_sel(cm, 1)
      }
      _ => ()
    }
  })
}

///|
fn init {
  ensure_bound(default_option("pairs") + "`")
  @core.define_option("autoCloseBrackets", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    if json_truthy(old) {
      ignore(cm.remove_key_map(close_brackets_keymap))
      cm.state().ext().remove(close_brackets_key)
    }
    if json_truthy(Some(val)) {
      ensure_bound(get_option(val, "pairs"))
      cm.state().ext()[close_brackets_key] = JsVal::wrap(val)
      cm.add_key_map(close_brackets_keymap)
    }
  })
}
