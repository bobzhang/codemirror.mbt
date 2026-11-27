// Hint sources (ports of addon/hint/anyword-hint.js,
// addon/hint/css-hint.js, addon/hint/xml-hint.js and
// addon/hint/html-hint.js).

///|
fn result_js(list : Array[JsVal], from : Pos, to : Pos) -> JsVal {
  let o = JsVal::object()
  o.set("list", @jsapi.js_array_of(list))
  o.set("from", pos_js(from))
  o.set("to", pos_js(to))
  o
}

///|
fn str_js(s : String) -> JsVal {
  JsVal::from_string(s)
}

// ---- anyword ----

///|
let anyword_word : RegExp = RegExp::new("[\\w$]+")

///|
extern "js" fn exec_global(re : RegExp, s : String) -> JsVal = "(r, s) => r.exec(s)"

///|
/// Complete from the words in the surrounding text.
pub fn anyword_hint(editor : Editor, options : JsVal) -> JsVal {
  let word = if options.truthy() && options.get("word").truthy() {
    RegExp::from_jsval(options.get("word"))
  } else {
    anyword_word
  }
  let range = if options.truthy() && options.get("range").truthy() {
    options.get("range").as_int()
  } else {
    500
  }
  let cur = editor.get_cursor()
  let cur_line = editor.get_line(cur.line).unwrap_or("")
  let end = cur.ch
  let mut start = end
  while start != 0 && word.matches(@js.str_char_at(cur_line, start - 1)) {
    start -= 1
  }
  let cur_word = if start != end {
    Some(@js.str_slice(cur_line, start, end))
  } else {
    None
  }
  let list = if options.truthy() && options.get("list").truthy() {
    options.get("list")
  } else {
    JsVal::array()
  }
  let seen : Map[String, Unit] = Map([])
  let re = RegExp::new(word.source(), flags="g")
  let mut dir = -1
  while dir <= 1 {
    let mut line = cur.line
    let mut lim = line + dir * range
    if lim < editor.first_line() {
      lim = editor.first_line()
    }
    if lim > editor.last_line() {
      lim = editor.last_line()
    }
    let end_line = lim + dir
    while line != end_line {
      let text = editor.get_line(line).unwrap_or("undefined")
      while true {
        let m = exec_global(re, text)
        if m.is_nullish() {
          break
        }
        let w = m.index(0).as_string()
        if line == cur.line && Some(w) == cur_word {
          continue
        }
        let prefix_ok = match cur_word {
          None => true
          Some(cw) => @js.str_last_index_of(w, cw, 0) == 0
        }
        if prefix_ok && !seen.contains(w) {
          seen[w] = ()
          list.push(str_js(w))
        }
      }
      line += dir
    }
    dir += 2
  }
  let r = result_js([], Pos::new(cur.line, start), Pos::new(cur.line, end))
  r.set("list", list)
  r
}

// ---- css ----

///|
let pseudo_classes : Array[String] = [
  "active", "after", "before", "checked", "default", "disabled", "empty", "enabled",
  "first-child", "first-letter", "first-line", "first-of-type", "focus", "hover",
  "in-range", "indeterminate", "invalid", "lang", "last-child", "last-of-type", "link",
  "not", "nth-child", "nth-last-child", "nth-last-of-type", "nth-of-type", "only-of-type",
  "only-child", "optional", "out-of-range", "placeholder", "read-only", "read-write",
  "required", "root", "selection", "target", "valid", "visited",
]

///|
let non_ident_re : RegExp = RegExp::new("[^\\w$_-]")

///|
/// Complete CSS properties, values and pseudo-classes.
pub fn css_hint(cm : Editor, _options : JsVal) -> JsVal {
  let cur = cm.get_cursor()
  let token = cm.get_token_at(cur)
  let (inner_mode, inner_state) = @mode.inner_mode(cm.get_mode(), token.state)
  if inner_mode.name != "css" {
    return JsVal::undefined()
  }
  if token.type_ == Some("keyword") &&
    @js.str_index_of("!important", token.string, 0) == 0 {
    return result_js(
      [str_js("!important")],
      Pos::new(cur.line, token.start),
      Pos::new(cur.line, token.end),
    )
  }
  let mut start = token.start
  let mut end = cur.ch
  let mut word = @js.str_slice(token.string, 0, end - start)
  if non_ident_re.matches(word) {
    word = ""
    start = cur.ch
    end = cur.ch
  }
  let spec = @mode.resolve_mode(@mode.ModeSpec::new("text/css"))
  let result = []
  let add_names = (names : Array[String]) => {
    for name in names {
      if word == "" || @js.str_last_index_of(name, word, 0) == 0 {
        result.push(str_js(name))
      }
    }
  }
  let add = (key : String) => {
    match spec.get(key) {
      Some(Object(o)) => add_names(o.keys().collect())
      _ => ()
    }
  }
  let st = match inner_state.get("state") {
    String(s) => s
    _ => ""
  }
  if st == "pseudo" || token.type_ == Some("variable-3") {
    add_names(pseudo_classes)
  } else if st == "block" || st == "maybeprop" {
    add("propertyKeywords")
  } else if st == "prop" || st == "parens" || st == "at" || st == "params" {
    add("valueKeywords")
    add("colorKeywords")
  } else if st == "media" || st == "media_parens" {
    add("mediaTypes")
    add("mediaFeatures")
  }
  if result.length() > 0 {
    result_js(result, Pos::new(cur.line, start), Pos::new(cur.line, end))
  } else {
    JsVal::undefined()
  }
}

// ---- xml ----

///|
fn matches_hint(hint : String, typed : String, match_in_middle : Bool) -> Bool {
  if match_in_middle {
    @js.str_index_of(hint, typed, 0) >= 0
  } else {
    @js.str_last_index_of(hint, typed, 0) == 0
  }
}

///|
let tag_word_re : RegExp = RegExp::new("\\btag\\b")

///|
let ends_gt_re : RegExp = RegExp::new(">$")

///|
let word_start_re : RegExp = RegExp::new("^\\w")

///|
let close_before_re : RegExp = RegExp::new("<\\/$")

///|
let open_before_re : RegExp = RegExp::new("<$")

///|
let at_name_re : RegExp = RegExp::new("([^\\s\\u00a0=<>\\\"\\']+)=$")

///|
let quote_re : RegExp = RegExp::new("['\"]")

///|
extern "js" fn has_own(o : JsVal, k : String) -> Bool = "(o, k) => Object.prototype.hasOwnProperty.call(o, k)"

///|
extern "js" fn own_keys(o : JsVal) -> JsVal =
  #|(o) => { var r = []; for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) r.push(k); return r }

///|
extern "js" fn merge_attrs(global_attrs : JsVal, attrs : JsVal) -> JsVal =
  #|(g, a) => { var set = {}; for (var nm in g) if (g.hasOwnProperty(nm)) set[nm] = g[nm]; for (var nm in a) if (a.hasOwnProperty(nm)) set[nm] = a[nm]; return set }

///|
extern "js" fn call_with_this(f : JsVal, this_ : JsVal, a : JsVal) -> JsVal = "(f, t, a) => f.call(t, a)"

///|
fn keys_of(o : JsVal) -> Array[String] {
  let k = own_keys(o)
  let out = []
  for i in 0..<k.length() {
    out.push(k.index(i).as_string())
  }
  out
}

///|
/// Complete XML tags and attributes from `options.schemaInfo`.
pub fn xml_hint(cm : Editor, options : JsVal) -> JsVal {
  let tags = if options.truthy() {
    options.get("schemaInfo")
  } else {
    JsVal::undefined()
  }
  let mut quote = if options.truthy() && options.get("quoteChar").truthy() {
    options.get("quoteChar").as_string()
  } else {
    "\""
  }
  let match_in_middle = options.truthy() &&
    options.get("matchInMiddle").truthy()
  if !tags.truthy() {
    return JsVal::undefined()
  }
  let cur = cm.get_cursor()
  let tok = cm.get_token_at(cur)
  let mut token_end = tok.end
  let mut token_string = tok.string
  if tok.end > cur.ch {
    token_end = cur.ch
    token_string = @js.str_slice(tok.string, 0, cur.ch - tok.start)
  }
  let token_type = tok.type_.unwrap_or("null")
  let token_start = tok.start
  let (inner_mode, inner_state) = @mode.inner_mode(cm.get_mode(), tok.state)
  guard inner_mode.funcs.get("xmlCurrentTag") is Some(current_tag) else {
    return JsVal::undefined()
  }
  let result : Array[JsVal] = []
  let mut replace_token = false
  let mut prefix : String? = None
  let tag = tag_word_re.matches(token_type) && !ends_gt_re.matches(token_string)
  let tag_name = tag && word_start_re.matches(token_string)
  let mut tag_start : Int32? = None
  let mut tag_type : String? = None
  if tag_name {
    let before = @js.str_slice(
      cm.get_line(cur.line).unwrap_or(""),
      if token_start - 2 > 0 {
        token_start - 2
      } else {
        0
      },
      token_start,
    )
    tag_type = if close_before_re.matches(before) {
      Some("close")
    } else if open_before_re.matches(before) {
      Some("open")
    } else {
      None
    }
    match tag_type {
      Some(t) =>
        tag_start = Some(token_start - (if t == "close" { 2 } else { 1 }))
      None => ()
    }
  } else if tag && token_string == "<" {
    tag_type = Some("open")
  } else if tag && token_string == "</" {
    tag_type = Some("close")
  }
  let tag_info = current_tag(inner_state)
  let returning = () => {
    result_js(
      result,
      if replace_token {
        Pos::new(cur.line, tag_start.unwrap_or(token_start))
      } else {
        cur
      },
      if replace_token {
        Pos::new(cur.line, token_end)
      } else {
        cur
      },
    )
  }
  if (!tag && tag_info is Null) || tag_type is Some(_) {
    if tag_name {
      prefix = Some(token_string)
    }
    replace_token = tag_type is Some(_)
    let context = match inner_mode.funcs.get("xmlCurrentContext") {
      Some(f) =>
        match f(inner_state) {
          Array(a) => a
          _ => []
        }
      None => []
    }
    let inner = match context.last() {
      Some(String(s)) => Some(s)
      _ => None
    }
    let cur_tag = match inner {
      Some(i) => tags.get(i)
      None => JsVal::undefined()
    }
    let child_list = match inner {
      Some(_) =>
        if cur_tag.truthy() {
          cur_tag.get("children")
        } else {
          JsVal::undefined()
        }
      None => tags.get("!top")
    }
    let prefix_ok = (name : String) => {
      match prefix {
        None => true
        Some(p) => p == "" || matches_hint(name, p, match_in_middle)
      }
    }
    if child_list.truthy() && tag_type != Some("close") {
      for i in 0..<child_list.length() {
        let c = child_list.index(i).as_string()
        if prefix_ok(c) {
          result.push(str_js("<" + c))
        }
      }
    } else if tag_type != Some("close") {
      for name in keys_of(tags) {
        if name != "!top" && name != "!attrs" && prefix_ok(name) {
          result.push(str_js("<" + name))
        }
      }
    }
    match inner {
      Some(i) if prefix.unwrap_or("") == "" ||
        (
          tag_type == Some("close") &&
          matches_hint(i, prefix.unwrap(), match_in_middle)
        ) => result.push(str_js("</" + i + ">"))
      _ => ()
    }
  } else {
    // Attribute completion
    let cur_tag = match tag_info {
      Object(o) =>
        match o.get("name") {
          Some(String(n)) => tags.get(n)
          _ => JsVal::undefined()
        }
      _ => JsVal::undefined()
    }
    let mut attrs = if cur_tag.truthy() {
      cur_tag.get("attrs")
    } else {
      JsVal::undefined()
    }
    let global_attrs = tags.get("!attrs")
    if !attrs.truthy() && !global_attrs.truthy() {
      return JsVal::undefined()
    }
    if !attrs.truthy() {
      attrs = global_attrs
    } else if global_attrs.truthy() {
      // Combine tag-local and global attributes
      attrs = merge_attrs(global_attrs, attrs)
    }
    if token_type == "string" || token_string == "=" {
      // A value
      let before = cm.get_range(
        Pos::new(cur.line, if cur.ch - 60 > 0 { cur.ch - 60 } else { 0 }),
        Pos::new(
          cur.line,
          if token_type == "string" {
            token_start
          } else {
            token_end
          },
        ),
      )
      guard at_name_re.match_str(before) is Some(at_name) else {
        return JsVal::undefined()
      }
      let name = at_name.group(1).unwrap_or("")
      if !has_own(attrs, name) {
        return JsVal::undefined()
      }
      let mut at_values = attrs.get(name)
      if !at_values.truthy() {
        return JsVal::undefined()
      }
      if at_values.is_function() {
        // Functions can be used to supply values for autocomplete widget
        at_values = call_with_this(at_values, JsVal::undefined(), ed(cm))
      }
      if token_type == "string" {
        prefix = Some(token_string)
        let mut n = 0
        if quote_re.matches(@js.str_char_at(token_string, 0)) {
          quote = @js.str_char_at(token_string, 0)
          prefix = Some(@js.str_slice(token_string, 1, token_string.length()))
          n += 1
        }
        let len = token_string.length()
        if quote_re.matches(@js.str_char_at(token_string, len - 1)) {
          quote = @js.str_char_at(token_string, len - 1)
          prefix = Some(substr(token_string, n, len - 2))
        }
        if n != 0 {
          // an opening quote
          let line = cm.get_line(cur.line).unwrap_or("")
          if line.length() > token_end &&
            @js.str_char_at(line, token_end) == quote {
            token_end += 1 // include a closing quote
          }
        }
        replace_token = true
      }
      let from_values = (at_values : JsVal) => {
        if at_values.truthy() {
          for i in 0..<at_values.length() {
            let v = at_values.index(i).as_string()
            match prefix {
              Some(p) if p != "" && !matches_hint(v, p, match_in_middle) => ()
              _ => result.push(str_js(quote + v + quote))
            }
          }
        }
        returning()
      }
      if at_values.truthy() && at_values.get("then").truthy() {
        return call_with_this(
          at_values.get("then"),
          at_values,
          @jsapi.js_function(args => from_values(args.index(0))),
        )
      }
      return from_values(at_values)
    } else {
      // An attribute name
      if token_type == "attribute" {
        prefix = Some(token_string)
        replace_token = true
      }
      for attr in keys_of(attrs) {
        match prefix {
          Some(p) if p != "" && !matches_hint(attr, p, match_in_middle) => ()
          _ => result.push(str_js(attr))
        }
      }
    }
  }
  returning()
}

///|
extern "js" fn substr(s : String, start : Int32, len : Int32) -> String = "(s, a, n) => s.substr(a, n)"

// ---- html ----

///|
extern "js" fn json_parse(s : String) -> JsVal = "(s) => JSON.parse(s)"

///|
/// `CodeMirror.htmlSchema`, built like the original's (the simple tags
/// share one object).
fn build_html_schema() -> JsVal {
  let s = json_parse(html_simple_tag_json)
  let own = json_parse(html_tags_json)
  let data = JsVal::object()
  for tag in html_tag_order {
    if html_simple_tags.contains(tag) {
      data.set(tag, s)
    } else {
      data.set(tag, own.get(tag))
    }
  }
  data
}

///|
let html_schema : Ref[JsVal?] = { val: None, }

///|
fn get_html_schema() -> JsVal {
  match html_schema.val {
    Some(s) => s
    None => {
      let s = build_html_schema()
      html_schema.val = Some(s)
      s
    }
  }
}

///|
/// Complete HTML tags and attributes.
pub fn html_hint(cm : Editor, options : JsVal) -> JsVal {
  let local = JsVal::object()
  local.set("schemaInfo", get_html_schema())
  if options.truthy() {
    for k in options.keys() {
      local.set(k, options.get(k))
    }
  }
  cmjs().get("hint").get("xml").call2(ed(cm), local)
}

///|
fn init {
  register_hint("anyword", anyword_hint)
  register_hint("css", css_hint)
  register_hint("xml", xml_hint)
  register_hint("html", html_hint)
  @jsapi.register_installer(cm => cm.set("htmlSchema", get_html_schema()))
}
