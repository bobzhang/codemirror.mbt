// Highlighting matches of the selection (port of
// addon/search/match-highlighter.js).

///|
priv struct HighlightOptions {
  style : String
  min_chars : Int32
  delay : Int32
  words_only : Bool
  annotate_scrollbar : Bool
  show_token : RegExp?
  trim : Bool
}

///|
priv struct HighlightState {
  options : HighlightOptions
  mut overlay : @mode.Mode?
  mut timeout : Int32?
  mut matchesonscroll : SearchAnnotation?
  mut active : Bool
  mut on_cursor : (Array[@core.EvArg]) -> Unit
  mut on_focus : ((Array[@core.EvArg]) -> Unit)?
}

///|
let highlighter_key : String = "matchHighlighter"

///|
fn highlighter(cm : Editor) -> HighlightState? {
  match cm.state().ext().get(highlighter_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
let word_char_re : RegExp = RegExp::new("[\\w$]")

///|
fn highlight_options_of_json(j : Json) -> HighlightOptions {
  let o = match j {
    Object(o) => o
    _ => Map([])
  }
  let num = (k : String, d : Int32) => {
    match o.get(k) {
      Some(Number(n, ..)) => n.to_int()
      Some(_) => 0
      None => d
    }
  }
  let bool = (k : String, d : Bool) => {
    match o.get(k) {
      Some(True) => true
      Some(False | Null) => false
      Some(Number(n, ..)) => n != 0.0
      Some(String(s)) => s != ""
      Some(_) => true
      None => d
    }
  }
  {
    style: match o.get("style") {
      Some(String(s)) => s
      Some(Null) => "null"
      Some(v) => v.stringify()
      None => "matchhighlight"
    },
    min_chars: num("minChars", 2),
    delay: num("delay", 100),
    words_only: bool("wordsOnly", false),
    annotate_scrollbar: bool("annotateScrollbar", false),
    show_token: match o.get("showToken") {
      None | Some(False | Null) => None
      Some(True) => Some(word_char_re)
      Some(v) =>
        match @mode.foreign_value(v) {
          Some(r) => Some(RegExp::from_jsval(r))
          None => Some(word_char_re)
        }
    },
    trim: bool("trim", true),
  }
}

///|
fn boundaries_around(stream : @mode.StringStream, re : RegExp) -> Bool {
  (
    stream.start == 0 ||
    !re.matches(@js.str_char_at(stream.string, stream.start - 1))
  ) &&
  (
    stream.pos == stream.string.length() ||
    !re.matches(@js.str_char_at(stream.string, stream.pos))
  )
}

///|
fn make_overlay(
  query : String,
  has_boundary : RegExp?,
  style : String,
) -> @mode.Mode {
  @mode.Mode::stateless("matchhighlight", stream => {
    if stream.match_str(query) &&
      (match has_boundary {
        None => true
        Some(re) => boundaries_around(stream, re)
      }) {
      return Some(style)
    }
    ignore(stream.next())
    if !stream.skip_to(@js.str_char_at(query, 0)) {
      stream.skip_to_end()
    }
    None
  })
}

///|
let escape_re : RegExp = RegExp::new("[\\\\\\[.+*?(){|^$]", flags="g")

///|
/// Escape the regexp metacharacters in `s` (upstream's
/// `query.replace(/[\\\[.+*?(){|^$]/g, "\\$&")`). The body is raw JavaScript.
extern "js" fn escape_query(s : String, re : RegExp) -> String =
  #|(s, r) => s.replace(r, "\\$&")

///|
let w_re : RegExp = RegExp::new("\\w")

///|
fn add_overlay(
  cm : Editor,
  st : HighlightState,
  query : String,
  has_boundary : RegExp?,
) -> Unit {
  let overlay = make_overlay(query, has_boundary, st.options.style)
  st.overlay = Some(overlay)
  cm.add_overlay(overlay)
  if st.options.annotate_scrollbar {
    let search_for = match has_boundary {
      Some(_) =>
        Pattern(
          RegExp::new(
            (if w_re.matches(@js.str_char_at(query, 0)) { "\\b" } else { "" }) +
            escape_query(query, escape_re) +
            (if w_re.matches(@js.str_char_at(query, query.length() - 1)) {
              "\\b"
            } else {
              ""
            }),
          ),
          multiline=true,
        )
      None => Text(query, case_fold=false)
    }
    st.matchesonscroll = Some(
      show_matches_on_scrollbar(
        cm,
        search_for,
        class_name="CodeMirror-selection-highlight-scrollbar",
      ),
    )
  }
}

///|
fn remove_highlight_overlay(cm : Editor, st : HighlightState) -> Unit {
  match st.overlay {
    Some(o) => {
      cm.remove_overlay(o)
      st.overlay = None
      match st.matchesonscroll {
        Some(m) => {
          m.clear()
          st.matchesonscroll = None
        }
        None => ()
      }
    }
    None => ()
  }
}

///|
let only_word_re : RegExp = RegExp::new("^\\w+$")

///|
let non_word_re : RegExp = RegExp::new("\\W")

///|
fn is_word(cm : Editor, from : Pos, to : Pos) -> Bool {
  let s = cm.get_range(from, to)
  if !only_word_re.matches(s) {
    return false
  }
  if from.ch > 0 {
    let chr = cm.get_range(Pos::new(from.line, from.ch - 1), from)
    if !non_word_re.matches(chr) {
      return false
    }
  }
  if to.ch < cm.get_line(from.line).unwrap_or("").length() {
    let chr = cm.get_range(to, Pos::new(to.line, to.ch + 1))
    if !non_word_re.matches(chr) {
      return false
    }
  }
  true
}

///|
let trim_re : RegExp = RegExp::new("^\\s+|\\s+$", flags="g")

///|
fn highlight_matches(cm : Editor) -> Unit {
  cm.operation(() => {
    guard highlighter(cm) is Some(st) else { return }
    remove_highlight_overlay(cm, st)
    match st.options.show_token {
      Some(re) if !cm.something_selected() => {
        let cur = cm.get_cursor()
        let line = cm.get_line(cur.line).unwrap_or("")
        let mut start = cur.ch
        let mut end = start
        while start != 0 && re.matches(@js.str_char_at(line, start - 1)) {
          start -= 1
        }
        while end < line.length() && re.matches(@js.str_char_at(line, end)) {
          end += 1
        }
        if start < end {
          add_overlay(cm, st, @js.str_slice(line, start, end), Some(re))
        }
        return
      }
      _ => ()
    }
    let from = cm.get_cursor(which="from")
    let to = cm.get_cursor(which="to")
    if from.line != to.line {
      return
    }
    if st.options.words_only && !is_word(cm, from, to) {
      return
    }
    let mut selection = cm.get_range(from, to)
    if st.options.trim {
      selection = trim_re.replace(selection, "")
    }
    if selection.length() >= st.options.min_chars {
      add_overlay(cm, st, selection, None)
    }
  })
}

///|
fn schedule_highlight(cm : Editor, st : HighlightState) -> Unit {
  match st.timeout {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  st.timeout = Some(
    @js.set_timeout(() => highlight_matches(cm), st.options.delay),
  )
}

///|
fn init {
  @core.define_option("highlightSelectionMatches", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    let truthy = (j : Json) => {
      match j {
        Null | False => false
        Number(n, ..) => n != 0.0
        String(s) => s != ""
        _ => true
      }
    }
    match old {
      Some(o) if truthy(o) =>
        match highlighter(cm) {
          Some(st) => {
            remove_highlight_overlay(cm, st)
            match st.timeout {
              Some(t) => @js.clear_timeout(t)
              None => ()
            }
            cm.off("cursorActivity", st.on_cursor)
            match st.on_focus {
              Some(f) => cm.off("focus", f)
              None => ()
            }
            cm.state().ext().remove(highlighter_key)
          }
          None => ()
        }
      _ => ()
    }
    if truthy(val) {
      let st : HighlightState = {
        options: highlight_options_of_json(val),
        overlay: None,
        timeout: None,
        matchesonscroll: None,
        active: false,
        on_cursor: _ => (),
        on_focus: None,
      }
      cm.state().ext()[highlighter_key] = JsVal::wrap(st)
      if cm.has_focus() {
        st.active = true
        highlight_matches(cm)
      } else {
        st.on_focus = Some(
          cm.on("focus", _ => {
            if !st.active {
              st.active = true
              schedule_highlight(cm, st)
            }
          }),
        )
      }
      st.on_cursor = cm.on("cursorActivity", _ => {
        if st.active || cm.has_focus() {
          schedule_highlight(cm, st)
        }
      })
    }
  })
}
