// Auto-closing XML/HTML tags (port of addon/edit/closetag.js).

///|
let html_dont_close : Array[String] = [
  "area", "base", "br", "col", "command", "embed", "hr", "img", "input", "keygen",
  "link", "meta", "param", "source", "track", "wbr",
]

///|
let html_indent : Array[String] = [
  "applet", "blockquote", "body", "button", "div", "dl", "fieldset", "form", "frameset",
  "h1", "h2", "h3", "h4", "h5", "h6", "head", "html", "iframe", "layer", "legend",
  "object", "ol", "p", "select", "table", "ul",
]

///|
fn json_strings(j : Json?) -> Array[String]? {
  match j {
    Some(Array(a)) =>
      Some(
        a.map(x => {
          match x {
            String(s) => s
            _ => x.stringify()
          }
        }),
      )
    _ => None
  }
}

///|
fn tag_option(opt : Json, key : String) -> Json? {
  match opt {
    Object(o) => o.get(key)
    _ => None
  }
}

///|
fn mode_func(mode : @mode.Mode, name : String, st : &@mode.ModeState) -> Json? {
  match mode.funcs.get(name) {
    Some(f) => Some(f(st))
    None => None
  }
}

///|
let quote_re : RegExp = RegExp::new("[\\\"\\']")

///|
fn auto_close_gt(cm : Editor) -> Unit raise {
  if input_disabled(cm) {
    raise @commands.Pass
  }
  let ranges = cm.list_selections()
  let replacements : Array[(Bool, String, Pos)] = []
  let opt = cm.get_option("autoCloseTags")
  for range in ranges {
    if !range.empty() {
      raise @commands.Pass
    }
    let pos = range.head()
    let tok = cm.get_token_at(pos)
    let (inner_mode, state) = @mode.inner_mode(cm.get_mode(), tok.state)
    let tag_info = mode_func(inner_mode, "xmlCurrentTag", state)
    let mut tag_name = match tag_info {
      Some(Object(o)) =>
        match o.get("name") {
          Some(String(n)) if n != "" => n
          _ => raise @commands.Pass
        }
      _ => raise @commands.Pass
    }
    let html = inner_mode.get_prop("configuration") is Some(String("html"))
    let dont_close_tags = match json_strings(tag_option(opt, "dontCloseTags")) {
      Some(t) if t.length() > 0 || tag_option(opt, "dontCloseTags") is Some(_) =>
        Some(t)
      _ => if html { Some(html_dont_close) } else { None }
    }
    let indent_tags = match json_strings(tag_option(opt, "indentTags")) {
      Some(t) => Some(t)
      None => if html { Some(html_indent) } else { None }
    }
    if tok.end > pos.ch {
      tag_name = @js.str_slice(
        tag_name,
        0,
        tag_name.length() - tok.end + pos.ch,
      )
    }
    let lower_tag_name = @js.to_lower(tag_name)
    let tag_close = match tag_info {
      Some(Object(o)) => json_truthy(o.get("close"))
      _ => false
    }
    let context = match mode_func(inner_mode, "xmlCurrentContext", state) {
      Some(c) => json_strings(Some(c)).unwrap_or([])
      None => []
    }
    // Don't process the '>' at the end of an end-tag or self-closing tag
    if tag_name == "" ||
      (
        tok.type_ == Some("string") &&
        (
          tok.end != pos.ch ||
          !quote_re.matches(char_at(tok.string, tok.string.length() - 1)) ||
          tok.string.length() == 1
        )
      ) ||
      (tok.type_ == Some("tag") && tag_close) ||
      @js.str_index_of(tok.string, "/", 0) == pos.ch - tok.start - 1 ||
      (match dont_close_tags {
        Some(t) => t.contains(lower_tag_name)
        None => false
      }) ||
      closing_tag_exists(cm, context, tag_name, pos, true) {
      raise @commands.Pass
    }
    match json_strings(tag_option(opt, "emptyTags")) {
      Some(empty) if empty.contains(tag_name) => {
        replacements.push((false, "/>", Pos::new(pos.line, pos.ch + 2)))
        continue
      }
      _ => ()
    }
    let indent = match indent_tags {
      Some(t) => t.contains(lower_tag_name)
      None => false
    }
    replacements.push(
      (
        indent,
        ">" + (if indent { "\n\n" } else { "" }) + "</" + tag_name + ">",
        if indent {
          Pos::new(pos.line + 1, 0)
        } else {
          Pos::new(pos.line, pos.ch + 1)
        },
      ),
    )
  }
  let dont_indent = json_truthy(tag_option(opt, "dontIndentOnAutoClose"))
  for i = ranges.length() - 1; i >= 0; i = i - 1 {
    let (indent, text, new_pos) = replacements[i]
    cm.replace_range(
      text,
      ranges[i].head(),
      to=ranges[i].anchor(),
      origin="+insert",
    )
    let sel = cm.list_selections().copy()
    sel[i] = @selection.Range::new(new_pos, new_pos)
    cm.set_selections(sel)
    if !dont_indent && indent {
      let dir = default_indent_dir(cm)
      cm.indent_line(new_pos.line, dir~, aggressive=true)
      cm.indent_line(new_pos.line + 1, dir~, aggressive=true)
    }
  }
}

///|
fn auto_close_current(cm : Editor, typing_slash : Bool) -> Unit raise {
  let ranges = cm.list_selections()
  let replacements = []
  let head = if typing_slash { "/" } else { "</" }
  let opt = cm.get_option("autoCloseTags")
  let dont_indent = json_truthy(tag_option(opt, "dontIndentOnSlash"))
  for range in ranges {
    if !range.empty() {
      raise @commands.Pass
    }
    let pos = range.head()
    let tok = cm.get_token_at(pos)
    let (inner_mode, state) = @mode.inner_mode(cm.get_mode(), tok.state)
    if typing_slash &&
      (
        tok.type_ == Some("string") ||
        char_at(tok.string, 0) != "<" ||
        tok.start != pos.ch - 1
      ) {
      raise @commands.Pass
    }
    // Kludge to get around the fact that we are not in XML mode when
    // completing in JS/CSS snippet in htmlmixed mode. Does not work for
    // other XML embedded languages (there is no general way to go from a
    // mixed mode to its current XML state).
    let mixed = inner_mode.name != "xml" && cm.get_mode().name == "htmlmixed"
    let mut replacement = if mixed && inner_mode.name == "javascript" {
      head + "script"
    } else if mixed && inner_mode.name == "css" {
      head + "style"
    } else {
      guard mode_func(inner_mode, "xmlCurrentContext", state) is Some(c) else {
        raise @commands.Pass
      }
      let context = json_strings(Some(c)).unwrap_or([])
      let top = if context.length() > 0 {
        context[context.length() - 1]
      } else {
        ""
      }
      if context.length() > 0 &&
        closing_tag_exists(cm, context, top, pos, false) {
        raise @commands.Pass
      }
      head + top
    }
    if char_at(cm.get_line(pos.line).unwrap_or(""), tok.end) != ">" {
      replacement += ">"
    }
    replacements.push(replacement)
  }
  cm.replace_selections(replacements)
  let ranges = cm.list_selections()
  if !dont_indent {
    for i = 0; i < ranges.length(); i = i + 1 {
      if i == ranges.length() - 1 ||
        ranges[i].head().line < ranges[i + 1].head().line {
        cm.indent_line(ranges[i].head().line, dir=default_indent_dir(cm))
      }
    }
  }
}

///|
/// Close the innermost open tag at each cursor (the `closeTag` command).
pub fn close_tag(cm : Editor) -> Unit raise {
  auto_close_current(cm, false)
}

///|
/// Whether a closing tag for `tag_name` exists after `pos` (accounting for
/// the open tags of the same name in `context`).
fn closing_tag_exists(
  cm : Editor,
  context : Array[String],
  tag_name : String,
  pos : Pos,
  new_tag : Bool,
) -> Bool {
  let end = if cm.last_line() + 1 < pos.line + 500 {
    cm.last_line() + 1
  } else {
    pos.line + 500
  }
  guard @fold.scan_for_closing_tag(cm, pos, None, end~) is Some(next_close) &&
    next_close.tag == tag_name else {
    return false
  }
  // If the immediate wrapping context contains onCx instances of the same
  // tag, a closing tag only exists if there are at least that many closing
  // tags of that type following.
  let mut on_cx = if new_tag { 1 } else { 0 }
  for i = context.length() - 1; i >= 0; i = i - 1 {
    if context[i] == tag_name {
      on_cx += 1
    } else {
      break
    }
  }
  let mut pos = next_close.to
  for i = 1; i < on_cx; i = i + 1 {
    guard @fold.scan_for_closing_tag(cm, pos, None, end~) is Some(next) &&
      next.tag == tag_name else {
      return false
    }
    pos = next.to
  }
  true
}

///|
fn init {
  @core.define_command("closeTag", close_tag)
  @core.define_option("autoCloseTags", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    if json_truthy(old) {
      ignore(cm.remove_key_map_named("autoCloseTags"))
    }
    if !json_truthy(Some(val)) {
      return
    }
    let bindings : Map[String, @commands.KeyBinding[@core.Editor]] = Map([])
    if !(tag_option(val, "whenClosing") is Some(False)) {
      bindings["'/'"] = Fn(cm => {
        if input_disabled(cm) {
          raise @commands.Pass
        }
        auto_close_current(cm, true)
      })
    }
    if !(tag_option(val, "whenOpening") is Some(False)) {
      bindings["'>'"] = Fn(auto_close_gt)
    }
    cm.add_key_map(@commands.KeyMap::new(bindings, name="autoCloseTags"))
  })
}
