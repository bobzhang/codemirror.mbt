// Showing search matches on the scrollbar (port of
// addon/search/matchesonscrollbar.js).

///|
/// The line range whose matches need recomputing.
struct Gap {
  mut from : Int32
  mut to : Int32
}

///|
/// Search matches shown on the scrollbar, kept up to date with changes.
pub struct SearchAnnotation {
  cm : Editor
  annotation : @scroll.Annotation
  query : Query
  max_matches : Int32
  mut gap : Gap?
  matches : Array[@scroll.ScrollAnnotation]
  mut update : Int32?
  mut change_handler : (Array[@core.EvArg]) -> Unit
}

///|
let max_matches_default : Int32 = 1000

///|
/// Show the matches of `query` on the scrollbar of `cm`.
pub fn show_matches_on_scrollbar(
  cm : Editor,
  query : Query,
  class_name~ : String = "CodeMirror-search-match",
  max_matches~ : Int32 = 0,
  scroll_button_height? : Int32,
) -> SearchAnnotation {
  let annotation = @scroll.annotate_scrollbar(
    cm,
    @scroll.AnnotationOptions::new(
      class_name=if class_name == "" {
        "CodeMirror-search-match"
      } else {
        class_name
      },
      scroll_button_height?,
      listen_for_changes=false,
    ),
  )
  let self : SearchAnnotation = {
    cm,
    annotation,
    query,
    max_matches: if max_matches == 0 {
      max_matches_default
    } else {
      max_matches
    },
    gap: Some({ from: cm.first_line(), to: cm.last_line() + 1, }),
    matches: [],
    update: None,
    change_handler: _ => (),
  }
  self.find_matches()
  self.annotation.update(self.matches)
  self.change_handler = cm.on("change", args => {
    match args.get(1) {
      Some(Change(change)) => self.on_change(change)
      _ => ()
    }
  })
  self
}

///|
fn SearchAnnotation::find_matches(self : SearchAnnotation) -> Unit {
  guard self.gap is Some(gap) else { return }
  let mut i = 0
  while i < self.matches.length() {
    let m = self.matches[i]
    if m.from.line >= gap.to {
      break
    }
    if m.to.line >= gap.from {
      ignore(self.matches.remove(i))
    } else {
      i += 1
    }
  }
  let cursor = SearchCursor::new(
    self.cm.get_doc(),
    self.query,
    pos=Pos::new(gap.from, 0),
  )
  while cursor.find_next() {
    let m : @scroll.ScrollAnnotation = {
      from: cursor.from().unwrap(),
      to: cursor.to().unwrap(),
      id: None,
    }
    if m.from.line >= gap.to {
      break
    }
    self.matches.insert(i, m)
    i += 1
    if self.matches.length() > self.max_matches {
      break
    }
  }
  self.gap = None
}

///|
fn offset_line(
  line : Int32,
  change_start : Int32,
  size_change : Int32,
) -> Int32 {
  if line <= change_start {
    line
  } else if change_start > line + size_change {
    change_start
  } else {
    line + size_change
  }
}

///|
fn SearchAnnotation::on_change(
  self : SearchAnnotation,
  change : @model.ChangeObj,
) -> Unit {
  let start_line = change.from.line
  let end_line = @model.change_end(change).line
  let size_change = end_line - change.to.line
  match self.gap {
    Some(gap) => {
      let f = offset_line(gap.from, start_line, size_change)
      gap.from = if f < change.from.line { f } else { change.from.line }
      let t = offset_line(gap.to, start_line, size_change)
      gap.to = if t > change.from.line { t } else { change.from.line }
    }
    None => self.gap = Some({ from: change.from.line, to: end_line + 1, })
  }
  if size_change != 0 {
    for i in 0..<self.matches.length() {
      let m = self.matches[i]
      let new_from = offset_line(m.from.line, start_line, size_change)
      let new_to = offset_line(m.to.line, start_line, size_change)
      if new_from != m.from.line || new_to != m.to.line {
        self.matches[i] = {
          from: if new_from != m.from.line {
            Pos::new(new_from, m.from.ch)
          } else {
            m.from
          },
          to: if new_to != m.to.line {
            Pos::new(new_to, m.to.ch)
          } else {
            m.to
          },
          id: m.id,
        }
      }
    }
  }
  match self.update {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  self.update = Some(
    @js.set_timeout(
      () => {
        self.find_matches()
        self.annotation.update(self.matches)
      },
      250,
    ),
  )
}

///|
/// Stop showing the matches.
pub fn SearchAnnotation::clear(self : SearchAnnotation) -> Unit {
  self.cm.off("change", self.change_handler)
  self.annotation.clear()
}

///|
fn query_of_search(q : SearchQuery, case_fold : Bool) -> Query {
  match q {
    QueryString(s) => Text(s, case_fold~)
    QueryRegExp(r) => Pattern(r, multiline=true)
  }
}

///|
fn init {
  show_matches_hook.val = (cm, q, case_fold) => {
    let a = show_matches_on_scrollbar(cm, query_of_search(q, case_fold))
    Some(() => a.clear())
  }
  @jsapi.define_extension("showMatchesOnScrollbar", (cm, args) => {
    let mut options = args.index(2)
    if options.is_string() {
      let o = JsVal::object()
      o.set("className", options)
      options = o
    }
    if options.is_nullish() {
      options = JsVal::object()
    }
    let q = args.index(0)
    let case_fold = args.index(1).truthy()
    let query = if is_regexp(q) {
      Pattern(
        RegExp::from_jsval(q),
        multiline=!options.get("multiline").strict_eq(JsVal::from_bool(false)),
      )
    } else {
      Text(q.as_string(), case_fold~)
    }
    let cls = options.get("className")
    let max = options.get("maxMatches")
    let h = options.get("scrollButtonHeight")
    let a = show_matches_on_scrollbar(
      @jsapi.editor_of_js(cm),
      query,
      class_name=if cls.truthy() { cls.as_string() } else { "" },
      max_matches=if max.truthy() { max.as_int() } else { 0 },
      scroll_button_height?=if h.truthy() { Some(h.as_int()) } else { None },
    )
    let o = JsVal::object()
    o.set(
      "clear",
      @jsapi.js_function(_ => {
        a.clear()
        JsVal::undefined()
      }),
    )
    o
  })
}
