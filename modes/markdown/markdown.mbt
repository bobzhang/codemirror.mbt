// Markdown mode (port of mode/markdown/markdown.js).

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
priv struct Conf {
  config : @mode.ModeConfig
  html_mode : @mode.Mode
  html_mode_missing : Bool
  highlight_formatting : Bool
  max_blockquote_depth : Int32
  task_lists : Bool
  strikethrough : Bool
  emoji : Bool
  fenced_code_block_highlighting : Bool
  fenced_code_block_default_mode : String
  xml : Bool
  token_types : Map[String, String]
  atx_header_re : @js.RegExp
  mut self_mode : @mode.Mode?
}

///|
fn Conf::tt(self : Conf, name : String) -> String {
  self.token_types.get(name).unwrap_or(name)
}

///|
#derive(Eq)
priv enum Fn {
  BlockNormal
  HtmlBlock
  Local
  InlineNormal
  LinkInline
  LinkHref
  LinkHrefInside(String)
  FootnoteLink
  FootnoteLinkInside
  FootnoteUrl
}

///|
/// The JS `state.list`: false, null or true.
#derive(Eq)
priv enum ListFlag {
  No
  Nul
  Yes
}

///|
/// The JS `state.indentationDiff`: null, undefined (after copying) or a
/// number.
priv enum IDiff {
  Null
  Undef
  V(Int32)
}

///|
priv struct LineInfo {
  stream : @mode.StringStream?
  mut header : Bool
  mut hr : Bool
  mut fenced_code_end : Bool
}

///|
priv struct MdState {
  conf : Conf
  mut f : Fn
  mut prev_line : LineInfo
  mut this_line : LineInfo
  mut block : Fn
  mut html_state : &@mode.ModeState?
  mut indentation : Int32
  mut local_mode : @mode.Mode?
  mut local_state : &@mode.ModeState?
  mut inline : Fn
  mut formatting : Array[String]?
  mut link_text : Bool
  mut link_href : Bool
  mut link_title : Bool
  mut code : Int32
  mut em : String?
  mut strong : String?
  mut header : Int32
  mut setext : Int32
  mut hr : Bool
  mut task_list : Bool
  mut task_open : Bool
  mut task_closed : Bool
  mut list : ListFlag
  list_stack : Array[Int32]
  mut quote : Int32
  mut indented_code : Bool
  mut trailing_space : Int32
  mut trailing_space_new_line : Bool
  mut strikethrough : Bool
  mut emoji : Bool
  mut image : Bool
  mut image_alt_text : Bool
  mut image_marker : Bool
  mut md_inside : Bool
  mut fenced_end_re : @js.RegExp?
  mut indentation_diff : IDiff
}

///|
let hr_re : @js.RegExp = re("^([*\\-_])(?:\\s*\\1){2,}\\s*$")

///|
let list_re : @js.RegExp = re("^(?:[*\\-+]|^[0-9]+([.)]))\\s+")

///|
let task_list_re : @js.RegExp = re("^\\[(x| )\\](?=\\s)", flags="i")

///|
let setext_header_re : @js.RegExp = re("^ {0,3}(?:\\={1,}|-{2,})\\s*$")

///|
let text_re : @js.RegExp = re("^[^#!\\[\\]*_\\\\<>` \"'(~:]+")

///|
let fenced_code_re : @js.RegExp = re(
  "^(~~~+|```+)[ \\t]*([\\w\\/+#-]*)[^\\n`]*$",
)

///|
let link_def_re : @js.RegExp = re("^\\s*\\[[^\\]]+?\\]:.*$")

///|
let punctuation : @js.RegExp = re(punctuation_source)

///|
let non_space_re : @js.RegExp = re("\\S")

///|
let space_re : @js.RegExp = re("\\s")

///|
fn get_mode(conf : Conf, name : String) -> @mode.Mode? {
  let name = match @mode.find_mode_by_name(name) {
    Some(n) => n
    None => name
  }
  let m = @mode.get_mode(conf.config, @mode.ModeSpec::new(name))
  if m.name == "null" {
    None
  } else {
    Some(m)
  }
}

///|
fn line_is_empty(line : LineInfo) -> Bool {
  match line.stream {
    None => true
    Some(s) => !non_space_re.matches(s.string)
  }
}

///|
fn new_line_info(stream : @mode.StringStream?) -> LineInfo {
  { stream, header: false, hr: false, fenced_code_end: false, }
}

///|
fn switch_inline(stream : @mode.StringStream, st : MdState, f : Fn) -> String? {
  st.f = f
  st.inline = f
  run_fn(f, stream, st)
}

///|
fn switch_block(stream : @mode.StringStream, st : MdState, f : Fn) -> String? {
  st.f = f
  st.block = f
  run_fn(f, stream, st)
}

///|
fn run_fn(f : Fn, stream : @mode.StringStream, st : MdState) -> String? {
  match f {
    BlockNormal => block_normal(stream, st)
    HtmlBlock => html_block(stream, st)
    Local => local_block(stream, st)
    InlineNormal => inline_normal(stream, st)
    LinkInline => link_inline(stream, st)
    LinkHref => link_href(stream, st)
    LinkHrefInside(end) => link_href_inside(end, stream, st)
    FootnoteLink => footnote_link(stream, st)
    FootnoteLinkInside => footnote_link_inside(stream, st)
    FootnoteUrl => footnote_url(stream, st)
  }
}

///|
/// Whether the inner XML state is at a point where an HTML block ends.
fn html_block_ended(conf : Conf, html_state : &@mode.ModeState) -> Bool {
  let (inner_mode, inner_state) = @mode.inner_mode(conf.html_mode, html_state)
  inner_mode.name == "xml" &&
  inner_state.get("tagStart") is Null &&
  inner_state.get("context") is Null &&
  (match inner_state.get("tokenize") {
    Object(o) => o.get("isInText") is Some(True)
    _ => false
  })
}

///|
fn blank_line(st : MdState) -> String? {
  // Reset linkTitle state
  st.link_title = false
  st.link_href = false
  st.link_text = false
  // Reset EM state
  st.em = None
  // Reset STRONG state
  st.strong = None
  // Reset strikethrough state
  st.strikethrough = false
  // Reset state.quote
  st.quote = 0
  // Reset state.indentedCode
  st.indented_code = false
  if st.f == HtmlBlock {
    let exit = st.conf.html_mode_missing ||
      (match st.html_state {
        Some(h) => html_block_ended(st.conf, h)
        None => false
      })
    if exit {
      st.f = InlineNormal
      st.block = BlockNormal
      st.html_state = None
    }
  }
  // Reset state.trailingSpace
  st.trailing_space = 0
  st.trailing_space_new_line = false
  // Mark this line as blank
  st.prev_line = st.this_line
  st.this_line = new_line_info(None)
  None
}

///|
fn block_normal(stream : @mode.StringStream, st : MdState) -> String? {
  let conf = st.conf
  let first_token_on_line = stream.column() == st.indentation
  let prev_line_is_empty = line_is_empty(st.prev_line)
  let prev_line_is_indented_code = st.indented_code
  let prev_line_is_hr = st.prev_line.hr
  let prev_line_is_list = st.list != No
  let max_non_code_indentation = st.list_stack.last().unwrap_or(0) + 3
  st.indented_code = false
  let line_indentation = st.indentation
  // compute once per line (on first token)
  if st.indentation_diff is Null {
    st.indentation_diff = V(st.indentation)
    if prev_line_is_list {
      st.list = Nul
      // While this list item's marker's indentation is less than the deepest
      // list item's content's indentation, pop the deepest list item
      // indentation off the stack, and update block indentation state
      while st.list_stack.length() > 0 && line_indentation < lst(st.list_stack) {
        st.list_stack.pop() |> ignore
        if st.list_stack.length() > 0 {
          st.indentation = lst(st.list_stack)
          // less than the first list's indent -> the line is no longer a list
        } else {
          st.list = No
        }
      }
      if st.list != No {
        st.indentation_diff = V(
          line_indentation - st.list_stack.last().unwrap_or(0),
        )
      }
    }
  }
  // not comprehensive (currently only for setext detection purposes)
  let allows_inline_continuation = !prev_line_is_empty &&
    !prev_line_is_hr &&
    !st.prev_line.header &&
    (!prev_line_is_list || !prev_line_is_indented_code) &&
    !st.prev_line.fenced_code_end
  let is_hr = (st.list == No || prev_line_is_hr || prev_line_is_empty) &&
    st.indentation <= max_non_code_indentation &&
    stream.matches(hr_re)
  let idiff = match st.indentation_diff {
    V(n) => n
    _ => -1
  }
  if idiff >= 4 &&
    (
      prev_line_is_indented_code ||
      st.prev_line.fenced_code_end ||
      st.prev_line.header ||
      prev_line_is_empty
    ) {
    stream.skip_to_end()
    st.indented_code = true
    return Some(conf.tt("code"))
  } else if stream.eat_space() {
    return None
  }
  if first_token_on_line && st.indentation <= max_non_code_indentation {
    match stream.match_re(conf.atx_header_re) {
      Some(m) if m.group(1).unwrap_or("").length() <= 6 => {
        st.quote = 0
        st.header = m.group(1).unwrap_or("").length()
        st.this_line.header = true
        if conf.highlight_formatting {
          st.formatting = Some(["header"])
        }
        st.f = st.inline
        return get_type(st)
      }
      Some(_) =>
        // The original consumed the match even when rejecting it.
        ()
      None => ()
    }
  }
  if st.indentation <= max_non_code_indentation && stream.eat(">") is Some(_) {
    st.quote = if first_token_on_line { 1 } else { st.quote + 1 }
    if conf.highlight_formatting {
      st.formatting = Some(["quote"])
    }
    ignore(stream.eat_space())
    return get_type(st)
  }
  if !is_hr &&
    st.setext == 0 &&
    first_token_on_line &&
    st.indentation <= max_non_code_indentation {
    match stream.match_re(list_re) {
      Some(m) => {
        let list_type = if m.group(1) is Some(_) { "ol" } else { "ul" }
        st.indentation = line_indentation + stream.current().length()
        st.list = Yes
        st.quote = 0
        // Add this list item's content's indentation to the stack
        st.list_stack.push(st.indentation)
        // Reset inline styles which shouldn't propagate across list items
        st.em = None
        st.strong = None
        st.code = 0
        st.strikethrough = false
        if conf.task_lists && stream.matches(task_list_re, consume=false) {
          st.task_list = true
        }
        st.f = st.inline
        if conf.highlight_formatting {
          st.formatting = Some(["list", "list-" + list_type])
        }
        return get_type(st)
      }
      None => ()
    }
  }
  if first_token_on_line && st.indentation <= max_non_code_indentation {
    match stream.match_re(fenced_code_re) {
      Some(m) => {
        st.quote = 0
        st.fenced_end_re = Some(re(m.group(1).unwrap_or("") + "+ *$"))
        // try switching mode
        st.local_mode = if conf.fenced_code_block_highlighting {
          let lang = m.group(2).unwrap_or("")
          get_mode(
            conf,
            if lang == "" {
              conf.fenced_code_block_default_mode
            } else {
              lang
            },
          )
        } else {
          None
        }
        match st.local_mode {
          Some(lm) => st.local_state = Some(@mode.start_state(lm))
          None => ()
        }
        st.f = Local
        st.block = Local
        if conf.highlight_formatting {
          st.formatting = Some(["code-block"])
        }
        st.code = -1
        return get_type(st)
      }
      None => ()
    }
  }
  // SETEXT has lowest block-scope precedence after HR, so check it after the
  // others (code, blockquote, list...)
  let setext_match = if st.setext != 0 {
    None
  } else if (!allows_inline_continuation || !prev_line_is_list) &&
    st.quote == 0 &&
    st.list == No &&
    st.code == 0 &&
    !is_hr &&
    !link_def_re.matches(stream.string) {
    match stream.look_ahead(1) {
      Some(next) => setext_header_re.match_str(next)
      None => None
    }
  } else {
    None
  }
  if st.setext != 0 || setext_match is Some(_) {
    if st.setext == 0 {
      st.header = if @js.str_char_at(setext_match.unwrap().text(), 0) == "=" {
        1
      } else {
        2
      }
      st.setext = st.header
    } else {
      st.header = st.setext
      // has no effect on type so we can reset it now
      st.setext = 0
      stream.skip_to_end()
      if conf.highlight_formatting {
        st.formatting = Some(["header"])
      }
    }
    st.this_line.header = true
    st.f = st.inline
    return get_type(st)
  } else if is_hr {
    stream.skip_to_end()
    st.hr = true
    st.this_line.hr = true
    return Some(conf.tt("hr"))
  } else if stream.peek() == Some("[") {
    return switch_inline(stream, st, FootnoteLink)
  }
  switch_inline(stream, st, st.inline)
}

///|
fn lst(a : Array[Int32]) -> Int32 {
  a[a.length() - 1]
}

///|
fn html_block(stream : @mode.StringStream, st : MdState) -> String? {
  let conf = st.conf
  let html_state = st.html_state.unwrap()
  let style = html_state.token(stream)
  if !conf.html_mode_missing {
    if html_block_ended(conf, html_state) ||
      (st.md_inside && @js.str_index_of(stream.current(), ">", 0) > -1) {
      st.f = InlineNormal
      st.block = BlockNormal
      st.html_state = None
    }
  }
  style
}

///|
fn local_block(stream : @mode.StringStream, st : MdState) -> String? {
  let conf = st.conf
  let curr_list_ind = st.list_stack.last().unwrap_or(0)
  let has_exited_list = st.indentation < curr_list_ind
  let max_fenced_end_ind = curr_list_ind + 3
  match st.fenced_end_re {
    Some(end_re) =>
      if st.indentation <= max_fenced_end_ind &&
        (has_exited_list || stream.matches(end_re)) {
        if conf.highlight_formatting {
          st.formatting = Some(["code-block"])
        }
        let return_type = if !has_exited_list { get_type(st) } else { None }
        st.local_mode = None
        st.local_state = None
        st.block = BlockNormal
        st.f = InlineNormal
        st.fenced_end_re = None
        st.code = 0
        st.this_line.fenced_code_end = true
        if has_exited_list {
          return switch_block(stream, st, st.block)
        }
        return return_type
      }
    None => ()
  }
  match st.local_state {
    Some(ls) if st.local_mode is Some(_) => ls.token(stream)
    _ => {
      stream.skip_to_end()
      Some(conf.tt("code"))
    }
  }
}

///|
/// Compute the style for the current inline state.
fn get_type(st : MdState) -> String? {
  let conf = st.conf
  let styles : Array[String] = []
  match st.formatting {
    Some(formatting) => {
      styles.push(conf.tt("formatting"))
      for f in formatting {
        styles.push(conf.tt("formatting") + "-" + f)
        if f == "header" {
          styles.push(
            conf.tt("formatting") + "-" + f + "-" + st.header.to_string(),
          )
        }
        // Add `formatting-quote` and `formatting-quote-#` for blockquotes.
        // Add `error` instead if the maximum blockquote nesting depth is
        // passed
        if f == "quote" {
          if conf.max_blockquote_depth == 0 ||
            conf.max_blockquote_depth >= st.quote {
            styles.push(
              conf.tt("formatting") + "-" + f + "-" + st.quote.to_string(),
            )
          } else {
            styles.push("error")
          }
        }
      }
    }
    None => ()
  }
  if st.task_open {
    styles.push("meta")
    return Some(styles.join(" "))
  }
  if st.task_closed {
    styles.push("property")
    return Some(styles.join(" "))
  }
  if st.link_href {
    styles.push(conf.tt("linkHref"))
    styles.push("url")
  } else {
    // Only apply inline styles to non-url text
    if st.strong is Some(_) {
      styles.push(conf.tt("strong"))
    }
    if st.em is Some(_) {
      styles.push(conf.tt("em"))
    }
    if st.strikethrough {
      styles.push(conf.tt("strikethrough"))
    }
    if st.emoji {
      styles.push(conf.tt("emoji"))
    }
    if st.link_text {
      styles.push(conf.tt("linkText"))
    }
    if st.code != 0 {
      styles.push(conf.tt("code"))
    }
    if st.image {
      styles.push(conf.tt("image"))
    }
    if st.image_alt_text {
      styles.push(conf.tt("imageAltText"))
      styles.push("link")
    }
    if st.image_marker {
      styles.push(conf.tt("imageMarker"))
    }
  }
  if st.header != 0 {
    styles.push(conf.tt("header"))
    styles.push(conf.tt("header") + "-" + st.header.to_string())
  }
  if st.quote != 0 {
    styles.push(conf.tt("quote"))
    // Add `quote-#` where the maximum for `#` is modeCfg.maxBlockquoteDepth
    if conf.max_blockquote_depth == 0 || conf.max_blockquote_depth >= st.quote {
      styles.push(conf.tt("quote") + "-" + st.quote.to_string())
    } else {
      styles.push(
        conf.tt("quote") + "-" + conf.max_blockquote_depth.to_string(),
      )
    }
  }
  if st.list != No {
    let list_mod = (st.list_stack.length() - 1) % 3
    if list_mod == 0 {
      styles.push(conf.tt("list1"))
    } else if list_mod == 1 || list_mod == -1 {
      // (-1 % 3 is -1 in JS, which is truthy but not 1: falls to list3)
      styles.push(
        if list_mod == 1 {
          conf.tt("list2")
        } else {
          conf.tt("list3")
        },
      )
    } else {
      styles.push(conf.tt("list3"))
    }
  }
  if st.trailing_space_new_line {
    styles.push("trailing-space-new-line")
  } else if st.trailing_space != 0 {
    styles.push(
      "trailing-space-" + (if st.trailing_space % 2 != 0 { "a" } else { "b" }),
    )
  }
  if styles.length() > 0 {
    Some(styles.join(" "))
  } else {
    None
  }
}

///|
fn handle_text(stream : @mode.StringStream, st : MdState) -> String?? {
  if stream.matches(text_re) {
    Some(get_type(st))
  } else {
    None
  }
}

///|
let only_hashes_re : @js.RegExp = re("^#+$")

///|
let regexp_special_re : @js.RegExp = re("([.?*+^\\[\\]\\\\(){}|-])", flags="g")

///|
let image_re : @js.RegExp = re("\\[[^\\]]*\\] ?(?:\\(|\\[)")

///|
let image_alt_re : @js.RegExp = re("[^\\]]*\\](\\(.*?\\)| ?\\[.*?\\])")

///|
let link_text_end_re : @js.RegExp = re("^.*?\\]")

///|
let link_after_re : @js.RegExp = re("\\(.*?\\)| ?\\[.*?\\]")

///|
let url_re : @js.RegExp = re("^(https?|ftps?):\\/\\/(?:[^\\\\>]|\\\\.)+>")

///|
let email_re : @js.RegExp = re("^[^> \\\\]+@(?:[^\\\\>]|\\\\.)+>")

///|
let html_open_re : @js.RegExp = re(
  "^(!--|\\?|!\\[CDATA\\[|[a-z][a-z0-9-]*(?:\\s+[a-z_:.\\-]+(?:\\s*=\\s*[^>]+)?)*\\s*(?:>|$))",
  flags="i",
)

///|
let md_attr_re : @js.RegExp = re("markdown\\s*=\\s*('|\"){0,1}1('|\"){0,1}")

///|
let html_close_re : @js.RegExp = re("^\\/\\w*?>")

///|
let non_ws_start_re : @js.RegExp = re("^[^\\s]")

///|
let emoji_re : @js.RegExp = re(
  "^(?:[a-z_\\d+][a-z_\\d+-]*|\\-[a-z_\\d+][a-z_\\d+-]*):",
)

///|
let trailing_spaces_re : @js.RegExp = re("^ +$")

///|
fn set_formatting(st : MdState, f : String) -> Unit {
  if st.conf.highlight_formatting {
    st.formatting = Some([f])
  }
}

///|
fn with_space(t : String?) -> String {
  match t {
    Some(s) if s != "" => s + " "
    _ => ""
  }
}

///|
fn inline_normal(stream : @mode.StringStream, st : MdState) -> String? {
  let conf = st.conf
  match handle_text(stream, st) {
    Some(style) => return style
    None => ()
  }
  if st.list == Yes {
    // List marker (*, +, -, 1., etc)
    st.list = Nul
    return get_type(st)
  }
  if st.task_list {
    let task_open = match stream.match_re(task_list_re) {
      Some(m) => m.group(1) == Some(" ")
      None => false
    }
    if task_open {
      st.task_open = true
    } else {
      st.task_closed = true
    }
    set_formatting(st, "task")
    st.task_list = false
    return get_type(st)
  }
  st.task_open = false
  st.task_closed = false
  if st.header != 0 && stream.matches(only_hashes_re) {
    set_formatting(st, "header")
    return get_type(st)
  }
  let ch = stream.next().unwrap_or("")
  // Matches link titles present on next line
  if st.link_title {
    st.link_title = false
    let match_ch = regexp_special_re.replace(
      if ch == "(" {
        ")"
      } else {
        ch
      },
      "\\$1",
    )
    let regex = "^\\s*(?:[^" + match_ch + "\\\\]+|\\\\\\\\|\\\\.)" + match_ch
    if stream.matches(re(regex)) {
      return Some(conf.tt("linkHref"))
    }
  }
  // If this block is changed, it may need to be updated in GFM mode
  if ch == "`" {
    let previous_formatting = st.formatting
    set_formatting(st, "code")
    ignore(stream.eat_while("`"))
    let count = stream.current().length()
    if st.code == 0 && (st.quote == 0 || count == 1) {
      st.code = count
      return get_type(st)
    } else if count == st.code {
      // Must be exact
      let t = get_type(st)
      st.code = 0
      return t
    } else {
      st.formatting = previous_formatting
      return get_type(st)
    }
  } else if st.code != 0 {
    return get_type(st)
  }
  if ch == "\\" {
    ignore(stream.next())
    if conf.highlight_formatting {
      let ty = get_type(st)
      let formatting_escape = conf.tt("formatting") + "-escape"
      return Some(
        match ty {
          Some(t) => t + " " + formatting_escape
          None => formatting_escape
        },
      )
    }
  }
  if ch == "!" && stream.matches(image_re, consume=false) {
    st.image_marker = true
    st.image = true
    set_formatting(st, "image")
    return get_type(st)
  }
  if ch == "[" && st.image_marker && stream.matches(image_alt_re, consume=false) {
    st.image_marker = false
    st.image_alt_text = true
    set_formatting(st, "image")
    return get_type(st)
  }
  if ch == "]" && st.image_alt_text {
    set_formatting(st, "image")
    let ty = get_type(st)
    st.image_alt_text = false
    st.image = false
    st.inline = LinkHref
    st.f = LinkHref
    return ty
  }
  if ch == "[" && !st.image {
    if st.link_text && stream.matches(link_text_end_re) {
      return get_type(st)
    }
    st.link_text = true
    set_formatting(st, "link")
    return get_type(st)
  }
  if ch == "]" && st.link_text {
    set_formatting(st, "link")
    let ty = get_type(st)
    st.link_text = false
    let next = if stream.matches(link_after_re, consume=false) {
      LinkHref
    } else {
      InlineNormal
    }
    st.inline = next
    st.f = next
    return ty
  }
  if ch == "<" && stream.matches(url_re, consume=false) {
    st.f = LinkInline
    st.inline = LinkInline
    set_formatting(st, "link")
    return Some(with_space(get_type(st)) + conf.tt("linkInline"))
  }
  if ch == "<" && stream.matches(email_re, consume=false) {
    st.f = LinkInline
    st.inline = LinkInline
    set_formatting(st, "link")
    return Some(with_space(get_type(st)) + conf.tt("linkEmail"))
  }
  if conf.xml && ch == "<" && stream.matches(html_open_re, consume=false) {
    let end = @js.str_index_of(stream.string, ">", stream.pos)
    if end != -1 {
      let atts = @js.str_slice(stream.string, stream.start, end)
      if md_attr_re.matches(atts) {
        st.md_inside = true
      }
    }
    stream.back_up(1)
    st.html_state = Some(@mode.start_state(conf.html_mode))
    return switch_block(stream, st, HtmlBlock)
  }
  if conf.xml && ch == "<" && stream.matches(html_close_re) {
    st.md_inside = false
    return Some("tag")
  } else if ch == "*" || ch == "_" {
    let mut len = 1
    let before = if stream.pos == 1 {
      " "
    } else {
      @js.str_char_at(stream.string, stream.pos - 2)
    }
    while len < 3 && stream.eat(ch) is Some(_) {
      len += 1
    }
    let after = stream.peek().unwrap_or(" ")
    // See http://spec.commonmark.org/0.27/#emphasis-and-strong-emphasis
    let left_flanking = !space_re.matches(after) &&
      (
        !punctuation.matches(after) ||
        space_re.matches(before) ||
        punctuation.matches(before)
      )
    let right_flanking = !space_re.matches(before) &&
      (
        !punctuation.matches(before) ||
        space_re.matches(after) ||
        punctuation.matches(after)
      )
    let mut set_em : Bool? = None
    let mut set_strong : Bool? = None
    if len % 2 != 0 {
      // Em
      if st.em is None &&
        left_flanking &&
        (ch == "*" || !right_flanking || punctuation.matches(before)) {
        set_em = Some(true)
      } else if st.em == Some(ch) &&
        right_flanking &&
        (ch == "*" || !left_flanking || punctuation.matches(after)) {
        set_em = Some(false)
      }
    }
    if len > 1 {
      // Strong
      if st.strong is None &&
        left_flanking &&
        (ch == "*" || !right_flanking || punctuation.matches(before)) {
        set_strong = Some(true)
      } else if st.strong == Some(ch) &&
        right_flanking &&
        (ch == "*" || !left_flanking || punctuation.matches(after)) {
        set_strong = Some(false)
      }
    }
    if set_strong is Some(_) || set_em is Some(_) {
      if conf.highlight_formatting {
        st.formatting = Some(
          if set_em is None {
            ["strong"]
          } else if set_strong is None {
            ["em"]
          } else {
            ["strong em"]
          },
        )
      }
      if set_em == Some(true) {
        st.em = Some(ch)
      }
      if set_strong == Some(true) {
        st.strong = Some(ch)
      }
      let t = get_type(st)
      if set_em == Some(false) {
        st.em = None
      }
      if set_strong == Some(false) {
        st.strong = None
      }
      return t
    }
  } else if ch == " " {
    if stream.eat("*") is Some(_) || stream.eat("_") is Some(_) {
      // Probably surrounded by spaces
      if stream.peek() == Some(" ") {
        // Surrounded by spaces, ignore
        return get_type(st)
      } else {
        // Not surrounded by spaces, back up pointer
        stream.back_up(1)
      }
    }
  }
  if conf.strikethrough {
    if ch == "~" && stream.eat_while(ch) {
      if st.strikethrough {
        // Remove strikethrough
        set_formatting(st, "strikethrough")
        let t = get_type(st)
        st.strikethrough = false
        return t
      } else if stream.matches(non_ws_start_re, consume=false) {
        // Add strikethrough
        st.strikethrough = true
        set_formatting(st, "strikethrough")
        return get_type(st)
      }
    } else if ch == " " {
      if stream.match_str("~~") {
        // Probably surrounded by space
        if stream.peek() == Some(" ") {
          // Surrounded by spaces, ignore
          return get_type(st)
        } else {
          // Not surrounded by spaces, back up pointer
          stream.back_up(2)
        }
      }
    }
  }
  if conf.emoji && ch == ":" && stream.matches(emoji_re) {
    st.emoji = true
    set_formatting(st, "emoji")
    let ret_type = get_type(st)
    st.emoji = false
    return ret_type
  }
  if ch == " " {
    if stream.matches(trailing_spaces_re, consume=false) {
      st.trailing_space += 1
    } else if st.trailing_space != 0 {
      st.trailing_space_new_line = true
    }
  }
  get_type(st)
}

///|
let not_gt_re : @js.RegExp = re("^[^>]+")

///|
fn link_inline(stream : @mode.StringStream, st : MdState) -> String? {
  let ch = stream.next()
  if ch == Some(">") {
    st.f = InlineNormal
    st.inline = InlineNormal
    set_formatting(st, "link")
    return Some(with_space(get_type(st)) + st.conf.tt("linkInline"))
  }
  ignore(stream.match_re(not_gt_re))
  Some(st.conf.tt("linkInline"))
}

///|
fn link_href(stream : @mode.StringStream, st : MdState) -> String? {
  // Check if space, and return NULL if so (to avoid marking the space)
  if stream.eat_space() {
    return None
  }
  let ch = stream.next()
  if ch == Some("(") || ch == Some("[") {
    let next = LinkHrefInside(if ch == Some("(") { ")" } else { "]" })
    st.f = next
    st.inline = next
    set_formatting(st, "link-string")
    st.link_href = true
    return get_type(st)
  }
  Some("error")
}

///|
let link_paren_re : @js.RegExp = re(
  "^(?:[^\\\\\\(\\)]|\\\\.|\\((?:[^\\\\\\(\\)]|\\\\.)*\\))*?(?=\\))",
)

///|
let link_bracket_re : @js.RegExp = re(
  "^(?:[^\\\\\\[\\]]|\\\\.|\\[(?:[^\\\\\\[\\]]|\\\\.)*\\])*?(?=\\])",
)

///|
fn link_href_inside(
  end_char : String,
  stream : @mode.StringStream,
  st : MdState,
) -> String? {
  let ch = stream.next()
  if ch == Some(end_char) {
    st.f = InlineNormal
    st.inline = InlineNormal
    set_formatting(st, "link-string")
    let return_state = get_type(st)
    st.link_href = false
    return return_state
  }
  ignore(
    stream.match_re(
      if end_char == ")" {
        link_paren_re
      } else {
        link_bracket_re
      },
    ),
  )
  st.link_href = true
  get_type(st)
}

///|
let footnote_re : @js.RegExp = re("^([^\\]\\\\]|\\\\.)*\\]:")

///|
fn footnote_link(stream : @mode.StringStream, st : MdState) -> String? {
  if stream.matches(footnote_re, consume=false) {
    st.f = FootnoteLinkInside
    ignore(stream.next()) // Consume [
    set_formatting(st, "link")
    st.link_text = true
    return get_type(st)
  }
  switch_inline(stream, st, InlineNormal)
}

///|
let footnote_body_re : @js.RegExp = re("^([^\\]\\\\]|\\\\.)+")

///|
fn footnote_link_inside(stream : @mode.StringStream, st : MdState) -> String? {
  if stream.match_str("]:") {
    st.f = FootnoteUrl
    st.inline = FootnoteUrl
    set_formatting(st, "link")
    let return_type = get_type(st)
    st.link_text = false
    return return_type
  }
  ignore(stream.match_re(footnote_body_re))
  Some(st.conf.tt("linkText"))
}

///|
let non_ws_run_re : @js.RegExp = re("^[^\\s]+")

///|
let link_title_re : @js.RegExp = re(
  "^(?:\\s+(?:\"(?:[^\"\\\\]|\\\\.)+\"|'(?:[^'\\\\]|\\\\.)+'|\\((?:[^)\\\\]|\\\\.)+\\)))?",
)

///|
fn footnote_url(stream : @mode.StringStream, st : MdState) -> String? {
  // Check if space, and return NULL if so (to avoid marking the space)
  if stream.eat_space() {
    return None
  }
  // Match URL
  ignore(stream.match_re(non_ws_run_re))
  // Check for link title
  if stream.peek() is None {
    // End of line, set flag to check next line
    st.link_title = true
  } else {
    // More content on line, check if link title
    ignore(stream.match_re(link_title_re))
  }
  st.f = InlineNormal
  st.inline = InlineNormal
  Some(st.conf.tt("linkHref") + " url")
}

///|
impl @mode.ModeState for MdState with fn copy(self) {
  {
    ..self,
    html_state: self.html_state.map(h => h.copy()),
    local_state: match self.local_mode {
      Some(_) => self.local_state.map(l => l.copy())
      None => None
    },
    formatting: None,
    list_stack: self.list_stack.copy(),
    // Not copied by the original (undefined in the copy).
    task_open: false,
    task_closed: false,
    image: false,
    image_alt_text: false,
    image_marker: false,
    indentation_diff: Undef,
  }
}

///|
let blank_re : @js.RegExp = re("^\\s*$")

///|
let leading_ws_re : @js.RegExp = re("^\\s*")

///|
let tab_re : @js.RegExp = re("\\t", flags="g")

///|
impl @mode.ModeState for MdState with fn token(self, stream) {
  // Reset state.formatting
  self.formatting = None
  let same_line = match self.this_line.stream {
    Some(s) => physical_equal(s, stream)
    None => false
  }
  if !same_line {
    self.header = 0
    self.hr = false
    if stream.matches(blank_re) {
      ignore(blank_line(self))
      return None
    }
    self.prev_line = self.this_line
    self.this_line = new_line_info(Some(stream))
    // Reset state.taskList
    self.task_list = false
    // Reset state.trailingSpace
    self.trailing_space = 0
    self.trailing_space_new_line = false
    if self.local_state is None {
      self.f = self.block
      if self.f != HtmlBlock {
        let m = stream.match_re(leading_ws_re).unwrap()
        let indentation = tab_re.replace(m.text(), "    ").length()
        self.indentation = indentation
        self.indentation_diff = Null
        if indentation > 0 {
          return None
        }
      }
    }
  }
  run_fn(self.f, stream, self)
}

///|
impl @mode.ModeState for MdState with fn blank_line(self) {
  blank_line(self)
}

///|
impl @mode.ModeState for MdState with fn inner_mode(self) {
  if self.block == HtmlBlock {
    match self.html_state {
      Some(h) => return Some((self.conf.html_mode, h))
      None => ()
    }
  }
  match (self.local_state, self.local_mode) {
    (Some(ls), Some(lm)) => Some((lm, ls))
    _ => Some((self.conf.self_mode.unwrap(), self))
  }
}

///|
impl @mode.ModeState for MdState with fn indent(self, text_after, line) {
  if self.block == HtmlBlock && self.conf.html_mode.has_indent {
    match self.html_state {
      Some(h) => return h.indent(text_after, line)
      None => ()
    }
  }
  match (self.local_state, self.local_mode) {
    (Some(ls), Some(lm)) if lm.has_indent => ls.indent(text_after, line)
    _ => None
  }
}

///|
impl @mode.ModeState for MdState with fn get(self, key) {
  let b = x => Json::boolean(x)
  match key {
    "code" => Json::number(self.code.to_double())
    "header" => Json::number(self.header.to_double())
    "quote" => Json::number(self.quote.to_double())
    "em" =>
      match self.em {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "strong" =>
      match self.strong {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "linkText" => b(self.link_text)
    "linkHref" => b(self.link_href)
    "strikethrough" => b(self.strikethrough)
    "list" =>
      match self.list {
        No => b(false)
        Nul => Json::null()
        Yes => b(true)
      }
    "listStack" =>
      Json::array(self.list_stack.map(n => Json::number(n.to_double())))
    "indentation" => Json::number(self.indentation.to_double())
    "taskList" => b(self.task_list)
    "hr" => b(self.hr)
    _ => Json::null()
  }
}

///|
/// Create a Markdown mode. Options (all as in the original):
/// `highlightFormatting`, `maxBlockquoteDepth`, `taskLists`,
/// `strikethrough`, `emoji`, `fencedCodeBlockHighlighting`,
/// `fencedCodeBlockDefaultMode`, `xml`, `tokenTypeOverrides`,
/// `allowAtxHeaderWithoutSpace`.
pub fn markdown_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let html_mode = @mode.get_mode(config, @mode.ModeSpec::new("text/html"))
  let token_types : Map[String, String] = {
    "header": "header",
    "code": "comment",
    "quote": "quote",
    "list1": "variable-2",
    "list2": "variable-3",
    "list3": "keyword",
    "hr": "hr",
    "image": "image",
    "imageAltText": "image-alt-text",
    "imageMarker": "image-marker",
    "formatting": "formatting",
    "linkInline": "link",
    "linkEmail": "link",
    "linkText": "link",
    "linkHref": "string",
    "em": "em",
    "strong": "strong",
    "strikethrough": "strikethrough",
    "emoji": "builtin",
  }
  match spec.get("tokenTypeOverrides") {
    Some(Object(o)) =>
      for k, v in o {
        if v is String(s) && s != "" && token_types.contains(k) {
          token_types[k] = s
        }
      }
    _ => ()
  }
  let conf : Conf = {
    config,
    html_mode,
    html_mode_missing: html_mode.name == "null",
    highlight_formatting: spec.get_bool("highlightFormatting"),
    max_blockquote_depth: spec.get_int("maxBlockquoteDepth").unwrap_or(0),
    task_lists: spec.get_bool("taskLists"),
    strikethrough: spec.get_bool("strikethrough"),
    emoji: spec.get_bool("emoji"),
    fenced_code_block_highlighting: spec.get_bool(
      "fencedCodeBlockHighlighting",
      default=true,
    ),
    fenced_code_block_default_mode: spec
    .get_string("fencedCodeBlockDefaultMode")
    .unwrap_or("text/plain"),
    xml: spec.get_bool("xml", default=true),
    token_types,
    atx_header_re: if spec.get_bool("allowAtxHeaderWithoutSpace") {
      re("^(#+)")
    } else {
      re("^(#+)(?: |$)")
    },
    self_mode: None,
  }
  let m = @mode.Mode::new(
    "markdown",
    _ => {
      let st : MdState = {
        conf,
        f: BlockNormal,
        prev_line: new_line_info(None),
        this_line: new_line_info(None),
        block: BlockNormal,
        html_state: None,
        indentation: 0,
        local_mode: None,
        local_state: None,
        inline: InlineNormal,
        formatting: None,
        link_text: false,
        link_href: false,
        link_title: false,
        code: 0,
        em: None,
        strong: None,
        header: 0,
        setext: 0,
        hr: false,
        task_list: false,
        task_open: false,
        task_closed: false,
        list: No,
        list_stack: [],
        quote: 0,
        indented_code: false,
        trailing_space: 0,
        trailing_space_new_line: false,
        strikethrough: false,
        emoji: false,
        image: false,
        image_alt_text: false,
        image_marker: false,
        md_inside: false,
        fenced_end_re: None,
        indentation_diff: Null,
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
    block_comment_start="<!--",
    block_comment_end="-->",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("markdown"),
    },
  )
  conf.self_mode = Some(m)
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("markdown", markdown_mode)
  @mode.define_mime("text/markdown", @mode.ModeSpec::new("markdown"))
  @mode.define_mime("text/x-markdown", @mode.ModeSpec::new("markdown"))
}

///|
fn init {
  register()
}
