///|
priv struct Conf[T] {
  start_html : () -> T
  start_fence : (String) -> T?
  html_ended : (T) -> Bool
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
  allow_atx_without_space : Bool
}

///|
fn[T] Conf::tt(self : Conf[T], name : String) -> String {
  self.token_types.get(name).unwrap_or(name)
}

///|
#derive(Eq)
priv enum Fn {
  BlockNormal
  HtmlBlock
  Local
  ClosingFence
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
priv struct LineInfo {
  text : (() -> String)?
  mut header : Bool
  mut hr : Bool
  mut fenced_code_end : Bool
}

///|
priv struct MdState[T] {
  conf : Conf[T]
  mut f : Fn
  mut prev_line : LineInfo
  mut this_line : LineInfo
  mut block : Fn
  mut html_state : T?
  mut indentation : Int32
  mut local_state : T?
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
  mut fence : String?
  mut indentation_diff : Int32?
}

///|
fn line_is_empty(line : LineInfo) -> Bool {
  match line.text {
    None => true
    Some(get) => {
      let text = get()
      @tokenizer.whitespace_end(text, 0) == text.length()
    }
  }
}

///|
fn new_line_info(text : (() -> String)?) -> LineInfo {
  { text, header: false, hr: false, fenced_code_end: false, }
}

///|
fn[T] switch_inline(stream : Cursor[T], st : MdState[T], f : Fn) -> String? {
  st.f = f
  st.inline = f
  run_fn(f, stream, st)
}

///|
fn[T] switch_block(stream : Cursor[T], st : MdState[T], f : Fn) -> String? {
  st.f = f
  st.block = f
  run_fn(f, stream, st)
}

///|
fn[T] run_fn(f : Fn, stream : Cursor[T], st : MdState[T]) -> String? {
  match f {
    BlockNormal => block_normal(stream, st)
    HtmlBlock => html_block(stream, st)
    Local => local_block(stream, st)
    ClosingFence => {
      guard st.closing_indent(stream) is Some((from, end, _)) && from == end else {
        st.f = Local
        return local_block(stream, st)
      }
      stream.skip_to_end()
      if st.conf.highlight_formatting {
        st.formatting = Some(["code-block"])
      }
      let style = get_type(st)
      st.leave_fence()
      style
    }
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
fn[T] blank_line(st : MdState[T]) -> String? {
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
        Some(h) => (st.conf.html_ended)(h)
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
fn[T] block_normal(stream : Cursor[T], st : MdState[T]) -> String? {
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
  if st.indentation_diff is None {
    st.indentation_diff = Some(st.indentation)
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
        st.indentation_diff = Some(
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
    stream.horizontal_rule()
  let idiff = st.indentation_diff.unwrap_or(-1)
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
    match
      stream.match_re(
        if conf.allow_atx_without_space {
          atx_free
        } else {
          atx_header
        },
      ) {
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
        if conf.task_lists && stream.task(false) is Some(_) {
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
        st.fence = Some(m.group(1).unwrap().to_owned())
        // try switching mode
        st.local_state = if conf.fenced_code_block_highlighting {
          let lang = m.group(2).map(v => v.to_owned()).unwrap_or("")
          (conf.start_fence)(
            if lang == "" {
              conf.fenced_code_block_default_mode
            } else {
              lang
            },
          )
        } else {
          None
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
    link_def_re.execute(stream.string[:]) is None {
    match (stream.next_line)() {
      Some(next) => setext_header_re.execute(next[:])
      None => None
    }
  } else {
    None
  }
  if st.setext != 0 || setext_match is Some(_) {
    if st.setext == 0 {
      st.header = if setext_match.unwrap().content()[0] == '=' { 1 } else { 2 }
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
fn[T] html_block(stream : Cursor[T], st : MdState[T]) -> String? {
  let conf = st.conf
  let html_state = st.html_state.unwrap()
  let style = stream.read_child(html_state)
  if !conf.html_mode_missing {
    if (conf.html_ended)(html_state) ||
      (st.md_inside && stream.current().contains(">")) {
      st.f = InlineNormal
      st.block = BlockNormal
      st.html_state = None
    }
  }
  style
}

///|
fn[T] MdState::leave_fence(self : MdState[T]) -> Unit {
  self.local_state = None
  self.block = BlockNormal
  self.f = InlineNormal
  self.fence = None
  self.code = 0
  self.this_line.fenced_code_end = true
}

///|
fn[T] local_block(stream : Cursor[T], st : MdState[T]) -> String? {
  if st.indentation < st.list_stack.last().unwrap_or(0) {
    if st.conf.highlight_formatting {
      st.formatting = Some(["code-block"])
    }
    st.leave_fence()
    return switch_block(stream, st, BlockNormal)
  }
  match st.local_state {
    Some(ls) => stream.read_child(ls)
    _ => {
      stream.skip_to_end()
      Some(st.conf.tt("code"))
    }
  }
}

///|
/// Compute the style for the current inline state.
fn[T] get_type(st : MdState[T]) -> String? {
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
fn[T] handle_text(stream : Cursor[T], st : MdState[T]) -> String?? {
  if stream.eat_text() {
    Some(get_type(st))
  } else {
    None
  }
}

///|
fn[T] set_formatting(st : MdState[T], f : String) -> Unit {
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
fn[T] inline_normal(stream : Cursor[T], st : MdState[T]) -> String? {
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
    let task_open = match stream.task(true) {
      Some(open) => open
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
    if stream.continued_title(if ch == "(" { ")" } else { ch }) {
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
    let end = stream.find_gt()
    if end != -1 {
      let atts = stream.string.unsafe_view(
        start=stream.start.max(0).min(end),
        end~,
      )
      if md_attr_re.execute(atts) is Some(_) {
        st.md_inside = true
      }
    }
    stream.back_up(1)
    st.html_state = Some((conf.start_html)())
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
      stream.char_at(stream.pos - 2)
    }
    while len < 3 && stream.eat(ch) is Some(_) {
      len += 1
    }
    let after = stream.peek().unwrap_or(" ")
    // See http://spec.commonmark.org/0.27/#emphasis-and-strong-emphasis
    let left_flanking = !is_space(after) &&
      (!is_punctuation(after) || is_space(before) || is_punctuation(before))
    let right_flanking = !is_space(before) &&
      (!is_punctuation(before) || is_space(after) || is_punctuation(after))
    let mut set_em : Bool? = None
    let mut set_strong : Bool? = None
    if len % 2 != 0 {
      // Em
      if st.em is None &&
        left_flanking &&
        (ch == "*" || !right_flanking || is_punctuation(before)) {
        set_em = Some(true)
      } else if st.em == Some(ch) &&
        right_flanking &&
        (ch == "*" || !left_flanking || is_punctuation(after)) {
        set_em = Some(false)
      }
    }
    if len > 1 {
      // Strong
      if st.strong is None &&
        left_flanking &&
        (ch == "*" || !right_flanking || is_punctuation(before)) {
        set_strong = Some(true)
      } else if st.strong == Some(ch) &&
        right_flanking &&
        (ch == "*" || !left_flanking || is_punctuation(after)) {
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
    if stream.remaining_spaces() {
      st.trailing_space += 1
    } else if st.trailing_space != 0 {
      st.trailing_space_new_line = true
    }
  }
  get_type(st)
}

///|
fn[T] link_inline(stream : Cursor[T], st : MdState[T]) -> String? {
  let ch = stream.next()
  if ch == Some(">") {
    st.f = InlineNormal
    st.inline = InlineNormal
    set_formatting(st, "link")
    return Some(with_space(get_type(st)) + st.conf.tt("linkInline"))
  }
  let from = slice_index(stream.string, stream.pos)
  stream.pos += @lexer.take_while(stream.string, from, c => c != '>') - from
  Some(st.conf.tt("linkInline"))
}

///|
fn[T] link_href(stream : Cursor[T], st : MdState[T]) -> String? {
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
fn[T] link_href_inside(
  end_char : String,
  stream : Cursor[T],
  st : MdState[T],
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
  stream.link_body(end_char)
  st.link_href = true
  get_type(st)
}

///|
fn[T] footnote_link(stream : Cursor[T], st : MdState[T]) -> String? {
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
fn[T] footnote_link_inside(stream : Cursor[T], st : MdState[T]) -> String? {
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
fn[T] footnote_url(stream : Cursor[T], st : MdState[T]) -> String? {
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
fn[T] MdState::closing_indent(
  self : MdState[T],
  stream : Cursor[T],
) -> (Int32, Int32, Int32)? {
  guard self.block == Local && self.fence is Some(opening) else { return None }
  let from = slice_index(stream.string, stream.pos)
  let origin = stream.line_start.max(0).min(stream.string.length())
  let list_indent = self.list_stack.last().unwrap_or(0)
  if from - origin > list_indent + 3 {
    return None
  }
  let end = @lexer.take_while(stream.string, origin.min(from), c => {
    c is (' ' | '\t')
  })
  let width = indentation_width(
    stream.string.unsafe_view(start=origin.min(end), end~),
  )
  if origin.max(from) <= end &&
    (width >= list_indent || self.local_state is Some(_)) &&
    width <= list_indent + 3 &&
    is_fence_end(stream.string, end, opening) {
    Some((from, end, width))
  } else {
    None
  }
}

///|
fn[T] MdState::read(
  self : MdState[T],
  stream : Cursor[T],
  same_line : Bool,
) -> String? {
  self.formatting = None
  if !same_line {
    // A copied editor state may continue on another line after only the indent.
    if self.f == ClosingFence {
      self.f = Local
    }
    self.header = 0
    self.hr = false
    if stream.matches(blank_re) {
      ignore(blank_line(self))
      return None
    }
    self.prev_line = self.this_line
    self.this_line = new_line_info(Some(stream.line_text))
    // Reset state.taskList
    self.task_list = false
    // Reset state.trailingSpace
    self.trailing_space = 0
    self.trailing_space_new_line = false
    // A closing fence belongs to Markdown even when the child would swallow
    // the indentation or an entire delimiter inside a multiline token.
    if self.closing_indent(stream) is Some((from, end, width)) {
      if self.local_state is None {
        self.indentation = width
        self.indentation_diff = None
      }
      self.f = ClosingFence
      if end > from {
        stream.pos += end - from
        return None
      }
      return run_fn(ClosingFence, stream, self)
    }
    if self.local_state is None {
      self.f = self.block
      if self.f != HtmlBlock {
        let m = stream.match_re(leading_ws_re).unwrap()
        let indentation = indentation_width(m.content())
        self.indentation = indentation
        self.indentation_diff = None
        if indentation > 0 {
          return None
        }
      }
    }
  }
  run_fn(self.f, stream, self)
}

///|
fn[T] Conf::new(
  options : Map[String, Json],
  start_html : () -> T,
  start_fence : (String) -> T?,
  html_ended : (T) -> Bool,
  html_mode_missing : Bool,
) -> Conf[T] {
  fn get_bool(k : String, fallback : Bool) -> Bool {
    match options.get(k) {
      Some(True) => true
      Some(False | Null) => false
      Some(Number(n, ..)) => n != 0.0
      Some(String(s)) => !s.is_empty()
      Some(_) => true
      None => fallback
    }
  }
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
  match options.get("tokenTypeOverrides") {
    Some(Object(o)) =>
      for k, v in o {
        if v is String(s) && s != "" && token_types.contains(k) {
          token_types[k] = s
        }
      }
    _ => ()
  }
  {
    start_html,
    start_fence,
    html_ended,
    html_mode_missing,
    highlight_formatting: get_bool("highlightFormatting", false),
    max_blockquote_depth: match options.get("maxBlockquoteDepth") {
      Some(Number(n, ..)) => n.to_int()
      _ => 0
    },
    task_lists: get_bool("taskLists", false),
    strikethrough: get_bool("strikethrough", false),
    emoji: get_bool("emoji", false),
    fenced_code_block_highlighting: get_bool(
      "fencedCodeBlockHighlighting", true,
    ),
    fenced_code_block_default_mode: (match
      options.get("fencedCodeBlockDefaultMode") {
      Some(String(s)) => Some(s)
      _ => None
    }).unwrap_or("text/plain"),
    xml: get_bool("xml", true),
    token_types,
    allow_atx_without_space: get_bool("allowAtxHeaderWithoutSpace", false),
  }
}

///|
fn[T] MdState::new(conf : Conf[T]) -> MdState[T] {
  {
    conf,
    f: BlockNormal,
    prev_line: new_line_info(None),
    this_line: new_line_info(None),
    block: BlockNormal,
    html_state: None,
    indentation: 0,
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
    fence: None,
    indentation_diff: None,
  }
}

///|
fn[T] MdState::active_child(self : MdState[T]) -> T? {
  if self.block == HtmlBlock {
    self.html_state
  } else {
    self.local_state
  }
}
