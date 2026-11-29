// Search and replace commands with dialogs (port of
// addon/search/search.js).

///|
using @core {type Editor}

///|
using @js {type Node, type Event}

///|
/// A search query: a string or a regexp.
pub(all) enum SearchQuery {
  QueryString(String)
  QueryRegExp(RegExp)
}

///|
priv struct SearchState {
  mut pos_from : Pos?
  mut pos_to : Pos?
  mut last_query : SearchQuery?
  mut query : SearchQuery?
  mut query_text : String?
  mut overlay : @mode.Mode?
  mut annotate : (() -> Unit)?
}

///|
let search_state_key : String = "search"

///|
fn get_search_state(cm : Editor) -> SearchState {
  match cm.state().ext().get(search_state_key) {
    Some(v) => v.unsafe_cast()
    None => {
      let st : SearchState = {
        pos_from: None,
        pos_to: None,
        last_query: None,
        query: None,
        query_text: None,
        overlay: None,
        annotate: None,
      }
      cm.state().ext()[search_state_key] = JsVal::wrap(st)
      st
    }
  }
}

///|
fn query_case_insensitive(query : SearchQuery) -> Bool {
  match query {
    QueryString(s) => s == @js.to_lower(s)
    QueryRegExp(_) => false
  }
}

///|
fn ignore_case(re : RegExp) -> Bool {
  @js.str_index_of(re.flags(), "i", 0) >= 0
}

///|
fn is_global(re : RegExp) -> Bool {
  @js.str_index_of(re.flags(), "g", 0) >= 0
}

///|
fn search_overlay(query : SearchQuery, case_insensitive : Bool) -> @mode.Mode {
  let re = match query {
    QueryString(s) =>
      RegExp::new(
        @js.escape_regexp(s),
        flags=if case_insensitive { "gi" } else { "g" },
      )
    QueryRegExp(r) =>
      if is_global(r) {
        r
      } else {
        RegExp::new(r.source(), flags=if ignore_case(r) { "gi" } else { "g" })
      }
  }
  @mode.Mode::stateless("search", stream => {
    let m = exec_at(re, stream.string, stream.pos)
    if !m.is_nullish() && match_index(m) == stream.pos {
      let len = match_text(m).length()
      stream.pos += if len == 0 { 1 } else { len }
      Some("searching")
    } else {
      if !m.is_nullish() {
        stream.pos = match_index(m)
      } else {
        stream.skip_to_end()
      }
      None
    }
  })
}

///|
/// A search cursor for a query (all-lowercase strings search
/// case-insensitively).
fn query_cursor(cm : Editor, query : SearchQuery, pos? : Pos) -> SearchCursor {
  get_search_cursor(
    cm,
    match query {
      QueryString(s) => Text(s, case_fold=query_case_insensitive(query))
      QueryRegExp(r) => Pattern(r, multiline=true)
    },
    pos?,
  )
}

///|
extern "js" fn parse_string(s : String) -> String =
  #|(s) => s.replace(/\\([nrt\\])/g, function(match, ch) {
  #|  if (ch == "n") return "\n"
  #|  if (ch == "r") return "\r"
  #|  if (ch == "t") return "\t"
  #|  if (ch == "\\") return "\\"
  #|  return match
  #|})

///|
extern "js" fn try_regexp(source : String, flags : String) -> JsVal =
  #|(s, f) => { try { return new RegExp(s, f) } catch (e) { return null } }

///|
let regexp_query_re : RegExp = RegExp::new("^\\/(.*)\\/([a-z]*)$")

///|
/// Parse the text of a search query: `/re/flags` is a regexp, anything else
/// a string (with `\n`, `\t`... escapes).
pub fn parse_query(query : String) -> SearchQuery {
  let q = match regexp_query_re.match_str(query) {
    Some(m) => {
      let flags = m.group(2).unwrap_or("")
      let re = try_regexp(
        m.group(1).unwrap_or(""),
        if @js.str_index_of(flags, "i", 0) == -1 {
          ""
        } else {
          "i"
        },
      )
      if re.is_nullish() {
        // Not a regular expression after all, do a string search
        QueryString(query)
      } else {
        QueryRegExp(RegExp::from_jsval(re))
      }
    }
    None => QueryString(parse_string(query))
  }
  let empty = match q {
    QueryString(s) => s == ""
    QueryRegExp(r) => r.matches("")
  }
  if empty {
    QueryRegExp(RegExp::new("x^"))
  } else {
    q
  }
}

///|
extern "js" fn regexp_string(re : RegExp) -> String = "(r) => String(r)"

///|
fn query_value(q : SearchQuery?) -> String? {
  match q {
    Some(QueryString(s)) => Some(s)
    Some(QueryRegExp(r)) => Some(regexp_string(r))
    None => None
  }
}

///|
fn start_search(cm : Editor, state : SearchState, query : String) -> Unit {
  state.query_text = Some(query)
  let q = parse_query(query)
  state.query = Some(q)
  match state.overlay {
    Some(o) => cm.remove_overlay(o)
    None => ()
  }
  let overlay = search_overlay(q, query_case_insensitive(q))
  state.overlay = Some(overlay)
  cm.add_overlay(overlay)
  match state.annotate {
    Some(clear) => {
      clear()
      state.annotate = None
    }
    None => ()
  }
  state.annotate = (show_matches_hook.val)(cm, q, query_case_insensitive(q))
}

///|
/// How search shows matches on the scrollbar (set by matchesonscrollbar):
/// returns a function clearing them.
let show_matches_hook : Ref[(Editor, SearchQuery, Bool) -> (() -> Unit)?] = {
  val: (_, _, _) => None,
}

///|
fn search_bottom(cm : Editor) -> Bool {
  match cm.get_option("search") {
    Object(o) =>
      match o.get("bottom") {
        Some(True) => true
        Some(Number(n, ..)) => n != 0.0
        Some(String(s)) => s != ""
        Some(Object(_) | Array(_)) => true
        _ => false
      }
    _ => false
  }
}

///|
fn find_next(cm : Editor, rev : Bool, callback? : (Pos, Pos) -> Unit) -> Unit {
  cm.operation(() => {
    let state = get_search_state(cm)
    guard state.query is Some(query) else { return }
    let mut cursor = query_cursor(
      cm,
      query,
      pos?=if rev { state.pos_from } else { state.pos_to },
    )
    if !cursor.find(rev) {
      cursor = query_cursor(
        cm,
        query,
        pos=if rev {
          Pos::new(cm.last_line(), 1 << 30)
        } else {
          Pos::new(cm.first_line(), 0)
        },
      )
      if !cursor.find(rev) {
        return
      }
    }
    let from = cursor.from().unwrap()
    let to = cursor.to().unwrap()
    cm.get_doc().set_selection(from, head=to)
    cm.scroll_range_into_view(from, to, margin=20.0)
    state.pos_from = Some(from)
    state.pos_to = Some(to)
    match callback {
      Some(f) => f(from, to)
      None => ()
    }
  })
}

///|
/// Stop the current search (removing its highlighting).
pub fn clear_search(cm : Editor) -> Unit {
  cm.operation(() => {
    let state = get_search_state(cm)
    state.last_query = state.query
    if state.query is None {
      return
    }
    state.query = None
    state.query_text = None
    match state.overlay {
      Some(o) => cm.remove_overlay(o)
      None => ()
    }
    match state.annotate {
      Some(clear) => {
        clear()
        state.annotate = None
      }
      None => ()
    }
  })
}

// Building the dialogs

///|
priv enum Child {
  T(String)
  E(Node)
}

///|
fn el(
  tag : String,
  props : Array[(String, String)],
  children : Array[Child],
) -> Node {
  let doc = @js.document()
  let element = if tag == "" {
    @js.create_fragment(doc)
  } else {
    @js.create_element(doc, tag)
  }
  for p in props {
    element.set_prop(p.0, JsVal::from_string(p.1))
  }
  for c in children {
    ignore(
      element.append_child(
        match c {
          T(s) => @js.create_text_node(doc, s)
          E(n) => n
        },
      ),
    )
  }
  element
}

///|
fn search_field(id? : String) -> Node {
  let props = [
    ("type", "text"),
    ("style", "width: 10em"),
    ("className", "CodeMirror-search-field"),
  ]
  match id {
    Some(i) => props.push(("id", i))
    None => ()
  }
  el("input", props, [])
}

///|
fn hint(cm : Editor) -> Node {
  el(
    "span",
    [("style", "color: #666"), ("className", "CodeMirror-search-hint")],
    [T(cm.phrase("(Use /re/ syntax for regexp search)"))],
  )
}

///|
fn get_query_dialog(cm : Editor) -> Node {
  let label = el("label", [("className", "CodeMirror-search-label")], [
    T(cm.phrase("Search:")),
    E(search_field(id="CodeMirror-search-field")),
  ])
  label.set_attribute("for", "CodeMirror-search-field")
  el("", [], [E(label), T(" "), E(hint(cm))])
}

///|
fn get_replace_query_dialog(cm : Editor) -> Node {
  el("", [], [T(" "), E(search_field()), T(" "), E(hint(cm))])
}

///|
fn get_replacement_query_dialog(cm : Editor) -> Node {
  el("", [], [
    E(
      el("span", [("className", "CodeMirror-search-label")], [
        T(cm.phrase("With:")),
      ]),
    ),
    T(" "),
    E(search_field()),
  ])
}

///|
fn get_do_replace_confirm(cm : Editor) -> Node {
  let button = (s : String) => E(el("button", [], [T(cm.phrase(s))]))
  el("", [], [
    E(
      el("span", [("className", "CodeMirror-search-label")], [
        T(cm.phrase("Replace?")),
      ]),
    ),
    T(" "),
    button("Yes"),
    T(" "),
    button("No"),
    T(" "),
    button("All"),
    T(" "),
    button("Stop"),
  ])
}

///|
fn dialog(
  cm : Editor,
  template : Node,
  deflt : String?,
  f : (String) -> Unit,
) -> Unit {
  ignore(
    @dialog.open_dialog(
      cm,
      Element(template),
      (v, _) => f(v),
      options=@dialog.DialogOptions::new(
        value?=deflt,
        select_value_on_open=true,
        bottom=search_bottom(cm),
      ),
    ),
  )
}

///|
/// The command bound to a key name in the editor's extra keys or key map.
fn command_for_key(cm : Editor, key_name : String) -> String? {
  let from_extra = match cm.options().extra_keys {
    Some(km) =>
      match km.bindings().get(key_name) {
        Some(Cmd(c)) => Some(c)
        _ => None
      }
    None => None
  }
  match from_extra {
    Some(c) => Some(c)
    None =>
      match @core.get_key_map_by_name(cm.options().key_map) {
        Some(km) =>
          match km.bindings().get(key_name) {
            Some(Cmd(c)) => Some(c)
            _ => None
          }
        None => None
      }
  }
}

///|
extern "js" fn set_opacity(n : Node, v : String) -> Unit = "(n, v) => { n.style.opacity = v }"

///|
fn do_search(
  cm : Editor,
  rev : Bool,
  persistent : Bool,
  immediate : Bool,
) -> Unit {
  let state = get_search_state(cm)
  if state.query is Some(_) {
    return find_next(cm, rev)
  }
  let selection = cm.get_selection()
  let q : SearchQuery? = if selection != "" {
    Some(QueryString(selection))
  } else {
    match state.last_query {
      Some(QueryRegExp(r)) if r.source() == "x^" => None
      other => other
    }
  }
  if persistent {
    let mut hiding : Node? = None
    let search_next = (query : String, event : Event) => {
      event.stop()
      if query == "" {
        return
      }
      if Some(query) != state.query_text {
        start_search(cm, state, query)
        state.pos_from = Some(cm.get_cursor())
        state.pos_to = state.pos_from
      }
      match hiding {
        Some(h) => set_opacity(h, "1")
        None => ()
      }
      find_next(cm, event.shift_key(), callback=(_, to) => {
        if to.line < 3 {
          match cm.get_wrapper_element().query_selector(".CodeMirror-dialog") {
            Some(d) if d.get_bounding_client_rect().bottom() - 4.0 >
              cm.cursor_coords(pos=to, mode="window").top() => {
              hiding = Some(d)
              set_opacity(d, ".4")
            }
            _ => ()
          }
        }
      })
    }
    ignore(
      @dialog.open_dialog(
        cm,
        Element(get_query_dialog(cm)),
        search_next,
        options=@dialog.DialogOptions::new(
          value?=query_value(q),
          select_value_on_open=true,
          close_on_enter=false,
          on_close=_ => clear_search(cm),
          on_key_down=(event, query, _) => {
            let cmd = match @core.key_name(event) {
              Some(name) => command_for_key(cm, name)
              None => None
            }
            match cmd {
              Some(
                "findNext"
                | "findPrev"
                | "findPersistentNext"
                | "findPersistentPrev" as c,
              ) => {
                event.stop()
                start_search(cm, get_search_state(cm), query)
                cm.exec_command(c) catch {
                  _ => ()
                }
              }
              Some("find" | "findPersistent") => {
                event.stop()
                search_next(query, event)
              }
              _ => ()
            }
            false
          },
          bottom=search_bottom(cm),
        ),
      ),
    )
    if immediate {
      match q {
        // (The original fails on a regexp here.)
        Some(QueryString(s)) if s != "" => {
          start_search(cm, state, s)
          find_next(cm, rev)
        }
        _ => ()
      }
    }
  } else {
    dialog(cm, get_query_dialog(cm), query_value(q), query => {
      if query != "" && state.query is None {
        cm.operation(() => {
          start_search(cm, state, query)
          state.pos_from = Some(cm.get_cursor())
          state.pos_to = state.pos_from
          find_next(cm, rev)
        })
      }
    })
  }
}

///|
extern "js" fn replace_groups(text : String, s : String, re : RegExp) -> String =
  #|(text, s, re) => { var match = s.match(re); return text.replace(/\$(\d)/g, function(_, i) { return match[i] }) }

///|
fn replacement_for(
  cm : Editor,
  query : SearchQuery,
  text : String,
  cursor : SearchCursor,
) -> String {
  match query {
    QueryString(_) => text
    QueryRegExp(re) =>
      replace_groups(
        text,
        cm.get_range(cursor.from().unwrap(), cursor.to().unwrap()),
        re,
      )
  }
}

///|
fn replace_all(cm : Editor, query : SearchQuery, text : String) -> Unit {
  cm.operation(() => {
    let cursor = query_cursor(cm, query)
    while cursor.find_next() {
      cursor.replace(replacement_for(cm, query, text, cursor))
    }
  })
}

///|
fn replace(cm : Editor, all : Bool) -> Unit {
  match cm.get_option("readOnly") {
    True | String(_) => return
    Number(n, ..) if n != 0.0 => return
    _ => ()
  }
  let selection = cm.get_selection()
  let query = if selection != "" {
    Some(selection)
  } else {
    query_value(get_search_state(cm).last_query)
  }
  let dialog_text = if all {
    cm.phrase("Replace all:")
  } else {
    cm.phrase("Replace:")
  }
  let fragment = el("", [], [
    E(el("span", [("className", "CodeMirror-search-label")], [T(dialog_text)])),
    E(get_replace_query_dialog(cm)),
  ])
  dialog(cm, fragment, query, query => {
    if query == "" {
      return
    }
    let query = parse_query(query)
    dialog(cm, get_replacement_query_dialog(cm), Some(""), text => {
      let text = parse_string(text)
      if all {
        replace_all(cm, query, text)
      } else {
        clear_search(cm)
        let cursor = Ref::Ref(
          query_cursor(cm, query, pos=cm.get_doc().get_cursor(which="from")),
        )
        let advance = Ref::Ref(fn() {  })
        let do_replace = () => {
          cursor.val.replace(replacement_for(cm, query, text, cursor.val))
          (advance.val)()
        }
        advance.val = () => {
          let start = cursor.val.from()
          if !cursor.val.find_next() {
            cursor.val = query_cursor(cm, query)
            if !cursor.val.find_next() {
              return
            }
            match (start, cursor.val.from()) {
              (Some(s), Some(f)) if f.line == s.line && f.ch == s.ch => return
              _ => ()
            }
          }
          let from = cursor.val.from().unwrap()
          let to = cursor.val.to().unwrap()
          cm.get_doc().set_selection(from, head=to)
          cm.scroll_range_into_view(from, to)
          @dialog.open_confirm(cm, Element(get_do_replace_confirm(cm)), [
            Some(_ => do_replace()),
            Some(_ => (advance.val)()),
            Some(_ => replace_all(cm, query, text)),
          ])
        }
        (advance.val)()
      }
    })
  })
}

///|
fn init {
  @core.define_option("search", { "bottom": false })
  @core.define_command("find", cm => {
    clear_search(cm)
    do_search(cm, false, false, false)
  })
  @core.define_command("findPersistent", cm => {
    clear_search(cm)
    do_search(cm, false, true, false)
  })
  @core.define_command("findPersistentNext", cm => {
    do_search(cm, false, true, true)
  })
  @core.define_command("findPersistentPrev", cm => {
    do_search(cm, true, true, true)
  })
  @core.define_command("findNext", cm => do_search(cm, false, false, false))
  @core.define_command("findPrev", cm => do_search(cm, true, false, false))
  @core.define_command("clearSearch", cm => clear_search(cm))
  @core.define_command("replace", cm => replace(cm, false))
  @core.define_command("replaceAll", cm => replace(cm, true))
}
