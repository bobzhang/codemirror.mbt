// Rendering the DOM representation of lines.

///|
let style_to_class_cache : Map[String, String] = Map([])

///|
let style_to_class_cache_with_mode : Map[String, String] = Map([])

///|
let blank_re : @js.RegExp = @js.RegExp::new("^\\s*$")

///|
let non_space_re : @js.RegExp = @js.RegExp::new("\\S+", flags="g")

///|
/// Convert a style as returned by a mode into a CSS class string.
fn interpret_token_style(style : String?, options : Options) -> String? {
  guard style is Some(style) else { return None }
  if style == "" || blank_re.matches(style) {
    return None
  }
  let cache = if options.add_mode_class {
    style_to_class_cache_with_mode
  } else {
    style_to_class_cache
  }
  match cache.get(style) {
    Some(c) => Some(c)
    None => {
      let c = non_space_re.replace(style, "cm-$&")
      cache[style] = c
      Some(c)
    }
  }
}

///|
/// Render the DOM representation of the text of a line. Also builds up a
/// 'line map', which points at the DOM nodes that represent specific
/// stretches of text, and is used by the measuring code.
fn build_line_content(cm : Editor, line_view : LineView) -> LineBuilder {
  // The padding-right forces the element to have a 'border', which is
  // needed on Webkit to be able to get line-level bounding rectangles.
  let content = elt_p(
    "span",
    style=if webkit { "padding-right: .1px" } else { "" },
  )
  let builder : LineBuilder = {
    pre: elt_p("pre", children=[content], class_name="CodeMirror-line"),
    content,
    col: 0,
    pos: 0,
    cm,
    trailing_space: false,
    split_spaces: cm.options.line_wrapping,
    map: [],
    bg_class: None,
    text_class: None,
    add_token: build_token,
  }
  let measure : LineMeasure = {
    map: [],
    cache: Map([]),
    maps: [],
    caches: [],
    heights: None,
    width: 0.0,
  }
  line_view.measure = Some(measure)

  // Iterate over the logical lines that make up this visual line.
  let rest_len = match line_view.rest {
    Some(r) => r.length()
    None => 0
  }
  for i in 0..<=rest_len {
    let line = if i != 0 {
      line_view.rest.unwrap()[i - 1]
    } else {
      line_view.line
    }
    builder.pos = 0
    builder.add_token = build_token
    // Optionally wire in some hacks into the token-rendering algorithm, to
    // deal with browser quirks.
    if has_bad_bidi_rects(cm.display.measure) {
      match get_order(line, cm.doc.direction) {
        Parts(order) =>
          builder.add_token = build_token_bad_bidi(builder.add_token, order)
        _ => ()
      }
    }
    builder.map = []
    let allow_frontier_update = match cm.display.external_measured {
      Some(ext) if physical_equal(ext, line_view) => None
      _ => line_no(line)
    }
    insert_line_content(
      line,
      builder,
      get_line_styles(cm.doc, highlight_config(cm), line, allow_frontier_update),
    )
    match line.style_classes {
      Some(sc) => {
        match sc.bg_class {
          Some(c) =>
            builder.bg_class = Some(
              join_classes(c, builder.bg_class.unwrap_or("")),
            )
          None => ()
        }
        match sc.text_class {
          Some(c) =>
            builder.text_class = Some(
              join_classes(c, builder.text_class.unwrap_or("")),
            )
          None => ()
        }
      }
      None => ()
    }

    // Ensure at least a single node is present, for measuring.
    if builder.map.length() == 0 {
      builder.map.push({
        start: 0,
        end: 0,
        node: builder.content.append_child(
          zero_width_element(cm.display.measure),
        ),
      })
    }

    // Store the map and a cache object for the current logical line
    if i == 0 {
      measure.map = builder.map
      measure.cache = Map([])
    } else {
      measure.maps.push(builder.map)
      measure.caches.push(Map([]))
    }
  }

  // See issue #2901
  if webkit {
    match builder.content.last_child() {
      Some(last) =>
        if @js.RegExp::new("\\bcm-tab\\b").matches(last.class_name()) ||
          last.query_selector(".cm-tab") is Some(_) {
          builder.content.set_class_name("cm-tab-wrap-hack")
        }
      None => ()
    }
  }
  cm.emitter.signal("renderLine", [
    Ed(cm),
    LineArg(line_view.line),
    NodeArg(builder.pre),
  ])
  if builder.pre.class_name() != "" {
    builder.text_class = Some(
      join_classes(builder.pre.class_name(), builder.text_class.unwrap_or("")),
    )
  }
  builder
}

///|
pub fn default_special_char_placeholder(ch : String) -> @js.Node {
  let token = elt("span", text="\u{2022}", class_name="cm-invalidchar")
  let title = "\\u" + int_to_hex(code_at(ch, 0))
  token.set_attribute("title", title)
  token.set_attribute("aria-label", title)
  token
}

///|
extern "js" fn int_to_hex(n : Int32) -> String = "(n) => n.toString(16)"

///|
/// Build up the DOM representation for a single token, and add it to the
/// line map. Takes care to render special characters separately.
fn build_token(
  builder : LineBuilder,
  text : String,
  style : String?,
  start_style : String?,
  end_style : String?,
  css : String?,
  attributes : Map[String, String]?,
) -> Unit {
  if text == "" {
    return
  }
  let display_text = if builder.split_spaces {
    split_spaces(text, builder.trailing_space)
  } else {
    text
  }
  let special = builder.cm.state.special_chars
  let content = if !special.matches(text) {
    builder.col += text.length()
    let content = text_node(display_text)
    builder.map.push({
      start: builder.pos,
      end: builder.pos + text.length(),
      node: content,
    })
    builder.pos += text.length()
    content
  } else {
    let content = @js.create_fragment(@js.document())
    let mut pos = 0
    while true {
      special.set_last_index(pos)
      let m = special.exec(text)
      let skipped = match m {
        Some(m) => m.index - pos
        None => text.length() - pos
      }
      if skipped != 0 {
        let txt = text_node(slice(display_text, pos, end=pos + skipped))
        ignore(content.append_child(txt))
        builder.map.push({
          start: builder.pos,
          end: builder.pos + skipped,
          node: txt,
        })
        builder.col += skipped
        builder.pos += skipped
      }
      guard m is Some(m) else { break }
      pos += skipped + 1
      let mt = m.text()
      let txt = if mt == "\t" {
        let tab_size = builder.cm.options.tab_size
        let tab_width = tab_size - builder.col % tab_size
        let txt = content.append_child(
          elt("span", text=@mode.space_str(tab_width), class_name="cm-tab"),
        )
        txt.set_attribute("role", "presentation")
        txt.set_attribute("cm-text", "\t")
        builder.col += tab_width
        txt
      } else if mt == "\r" || mt == "\n" {
        let txt = content.append_child(
          elt(
            "span",
            text=if mt == "\r" { "\u{240d}" } else { "\u{2424}" },
            class_name="cm-invalidchar",
          ),
        )
        txt.set_attribute("cm-text", mt)
        builder.col += 1
        txt
      } else {
        let txt = (builder.cm.options.special_char_placeholder)(mt)
        txt.set_attribute("cm-text", mt)
        ignore(content.append_child(txt))
        builder.col += 1
        txt
      }
      builder.map.push({ start: builder.pos, end: builder.pos + 1, node: txt, })
      builder.pos += 1
    }
    content
  }
  builder.trailing_space = code_at(display_text, text.length() - 1) == 32
  if style is Some(_) ||
    start_style is Some(_) ||
    end_style is Some(_) ||
    css is Some(_) ||
    attributes is Some(_) {
    let mut full_style = style.unwrap_or("")
    match start_style {
      Some(s) => full_style = full_style + s
      None => ()
    }
    match end_style {
      Some(s) => full_style = full_style + s
      None => ()
    }
    let token = elt(
      "span",
      children=[content],
      class_name=full_style,
      style=css.unwrap_or(""),
    )
    match attributes {
      Some(attrs) =>
        for k, v in attrs {
          if k != "style" && k != "class" {
            token.set_attribute(k, v)
          }
        }
      None => ()
    }
    ignore(builder.content.append_child(token))
    return
  }
  ignore(builder.content.append_child(content))
}

///|
let double_space_re : @js.RegExp = @js.RegExp::new("  ")

///|
/// Change some spaces to NBSP to prevent the browser from collapsing
/// trailing spaces at the end of a line when rendering text.
fn split_spaces(text : String, trailing_before : Bool) -> String {
  if text.length() > 1 && !double_space_re.matches(text) {
    return text
  }
  let mut space_before = trailing_before
  let result = StringBuilder()
  for i in 0..<text.length() {
    let mut ch = char_at(text, i)
    if ch == " " &&
      space_before &&
      (i == text.length() - 1 || code_at(text, i + 1) == 32) {
      ch = "\u{a0}"
    }
    result.write_string(ch)
    space_before = ch == " "
  }
  result.to_string()
}

///|
/// Work around nonsense dimensions being reported for stretches of
/// right-to-left text.
fn build_token_bad_bidi(
  inner : (
    LineBuilder,
    String,
    String?,
    String?,
    String?,
    String?,
    Map[String, String]?,
  ) -> Unit,
  order : Array[@model.BidiSpan],
) -> (
  LineBuilder,
  String,
  String?,
  String?,
  String?,
  String?,
  Map[String, String]?,
) -> Unit {
  (builder, text, style, start_style, end_style, css, attributes) => {
    let style = Some(
      match style {
        Some(s) => s + " cm-force-border"
        None => "cm-force-border"
      },
    )
    let mut start = builder.pos
    let end = start + text.length()
    let mut text = text
    let mut start_style = start_style
    while true {
      // Find the part that overlaps with the start of this text
      let mut part = order[0]
      for p in order {
        part = p
        if p.to > start && p.from <= start {
          break
        }
      }
      if part.to >= end {
        return inner(
          builder, text, style, start_style, end_style, css, attributes,
        )
      }
      inner(
        builder,
        slice(text, 0, end=part.to - start),
        style,
        start_style,
        None,
        css,
        attributes,
      )
      start_style = None
      text = slice(text, part.to - start)
      start = part.to
    }
  }
}

///|
fn build_collapsed_span(
  builder : LineBuilder,
  size : Int32,
  marker : TextMarker,
  ignore_widget : Bool,
) -> Unit {
  let mut widget = if ignore_widget {
    None
  } else {
    marker.opts.widget_node.map(ViewNode::node)
  }
  match widget {
    Some(w) =>
      builder.map.push({ start: builder.pos, end: builder.pos + size, node: w, })
    None => ()
  }
  if !ignore_widget && builder.cm.display.input.needs_content_attribute() {
    let w = match widget {
      Some(w) => w
      None =>
        builder.content.append_child(@js.create_element(@js.document(), "span"))
    }
    w.set_attribute("cm-marker", marker.id.to_string())
    widget = Some(w)
  }
  match widget {
    Some(w) => {
      builder.cm.display.input.set_uneditable(w)
      ignore(builder.content.append_child(w))
    }
    None => ()
  }
  builder.pos += size
  builder.trailing_space = false
}

///|
/// Outputs a number of spans to make up a line, taking highlighting and
/// marked text into account.
fn insert_line_content(
  line : Line,
  builder : LineBuilder,
  styles : LineStyles,
) -> Unit {
  let all_text = line.text
  let mut at = 0
  guard line.marked_spans is Some(spans) else {
    for k in 0..<styles.ends.length() {
      let end = styles.ends[k]
      (builder.add_token)(
        builder,
        slice(all_text, at, end~),
        interpret_token_style(styles.styles[k], builder.cm.options),
        None,
        None,
        None,
        None,
      )
      at = end
    }
  }
  let len = all_text.length()
  let mut pos = 0
  let mut k = 0
  let mut text = ""
  let mut style : String? = None
  let mut css = ""
  let mut next_change = 0
  let mut span_style = ""
  let mut span_end_style = ""
  let mut span_start_style = ""
  let mut collapsed : MarkedSpan? = None
  let mut attributes : Map[String, String]? = None
  let infinity = 1 << 30
  while true {
    if next_change == pos {
      // Update current marker set
      span_style = ""
      span_end_style = ""
      span_start_style = ""
      css = ""
      attributes = None
      collapsed = None
      next_change = infinity
      let found_bookmarks = []
      let end_styles : Array[(String, Int32)] = []
      for sp in spans {
        let m = sp.marker
        let sp_from = sp.from.unwrap_or(0)
        if m.type_ == "bookmark" &&
          sp.from == Some(pos) &&
          m.opts.widget_node is Some(_) {
          found_bookmarks.push(m)
        } else if sp_from <= pos &&
          (match sp.to {
            None => true
            Some(t) =>
              t > pos || (m.opts.collapsed && t == pos && sp_from == pos)
          }) {
          match sp.to {
            Some(t) =>
              if t != pos && next_change > t {
                next_change = t
                span_end_style = ""
              }
            None => ()
          }
          match m.opts.class_name {
            Some(c) => span_style = span_style + " " + c
            None => ()
          }
          match m.opts.css {
            Some(c) => css = (if css != "" { css + ";" } else { "" }) + c
            None => ()
          }
          match m.opts.start_style {
            Some(s) =>
              if sp_from == pos {
                span_start_style = span_start_style + " " + s
              }
            None => ()
          }
          match m.opts.end_style {
            Some(s) =>
              if sp.to == Some(next_change) {
                end_styles.push((s, next_change))
              }
            None => ()
          }
          // support for the old title property
          match m.opts.title {
            Some(t) => {
              let a = match attributes {
                Some(a) => a
                None => {
                  let a = Map([])
                  attributes = Some(a)
                  a
                }
              }
              a["title"] = t
            }
            None => ()
          }
          match m.opts.attributes {
            Some(attrs) => {
              let a = match attributes {
                Some(a) => a
                None => {
                  let a = Map([])
                  attributes = Some(a)
                  a
                }
              }
              for ak, av in attrs {
                a[ak] = av
              }
            }
            None => ()
          }
          if m.opts.collapsed &&
            (match collapsed {
              None => true
              Some(c) => compare_collapsed_markers(c.marker, m) < 0
            }) {
            collapsed = Some(sp)
          }
        } else if sp_from > pos && next_change > sp_from {
          next_change = sp_from
        }
      }
      for es in end_styles {
        if es.1 == next_change {
          span_end_style = span_end_style + " " + es.0
        }
      }
      if collapsed is None || collapsed.unwrap().from == Some(pos) {
        for b in found_bookmarks {
          build_collapsed_span(builder, 0, b, false)
        }
      }
      match collapsed {
        Some(c) =>
          if c.from.unwrap_or(0) == pos {
            build_collapsed_span(
              builder,
              (match c.to {
                None => len + 1
                Some(t) => t
              }) -
              pos,
              c.marker,
              c.from is None,
            )
            if c.to is None {
              return
            }
            if c.to == Some(pos) {
              collapsed = None
            }
          }
        None => ()
      }
    }
    if pos >= len {
      break
    }
    let upto = imin(len, next_change)
    while true {
      if text != "" {
        let end = pos + text.length()
        if collapsed is None {
          let token_text = if end > upto {
            slice(text, 0, end=upto - pos)
          } else {
            text
          }
          (builder.add_token)(
            builder,
            token_text,
            Some(
              match style {
                Some(s) => s + span_style
                None => span_style
              },
            ),
            Some(span_start_style),
            Some(
              if pos + token_text.length() == next_change {
                span_end_style
              } else {
                ""
              },
            ),
            if css == "" {
              None
            } else {
              Some(css)
            },
            attributes,
          )
        }
        if end >= upto {
          text = slice(text, upto - pos)
          pos = upto
          break
        }
        pos = end
        span_start_style = ""
      }
      let end = styles.ends[k]
      text = slice(all_text, at, end~)
      at = end
      style = interpret_token_style(styles.styles[k], builder.cm.options)
      k += 1
    }
  }
}

///|
/// Create a line view for the given line.
fn LineView::new(doc : Doc, line : Line, line_n : Int32) -> LineView {
  let rest = visual_line_continued(line)
  {
    line,
    rest,
    size: match rest {
      Some(r) => line_no_(lst(r)) - line_n + 1
      None => 1
    },
    node: None,
    text: None,
    hidden: line_is_hidden(doc, line),
    measure: None,
    changes: None,
    line_number: None,
    gutter: None,
    gutter_background: None,
    background: None,
    bg_class: None,
    text_class: None,
    alignable: None,
    line_n,
    built: None,
  }
}

///|
/// Create a range of LineView objects for the given lines.
fn build_view_array(cm : Editor, from : Int32, to : Int32) -> Array[LineView] {
  let array = []
  let mut pos = from
  while pos < to {
    let view = LineView::new(cm.doc, get_line(cm.doc, pos), pos)
    pos += view.size
    array.push(view)
  }
  array
}
