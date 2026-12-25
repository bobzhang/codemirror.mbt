// Search cursors (port of addon/search/searchcursor.js).

///|
using @js {type RegExp, type JsVal}

///|
using @model {type Doc}

///|
using @selection {type Pos}

///|
fn regexp_flags(re : RegExp) -> String {
  re.flags()
}

///|
fn ensure_flags(re : RegExp, flags : String) -> RegExp {
  let current = regexp_flags(re)
  let mut target = current
  for i in 0..<flags.length() {
    let c = @js.str_char_at(flags, i)
    if @js.str_index_of(target, c, 0) == -1 {
      target += c
    }
  }
  if current == target {
    re
  } else {
    RegExp::new(re.source(), flags=target)
  }
}

///|
let multiline_hint_re : RegExp = RegExp::new(
  (
    #|\\s|\\n|\n|\\W|\\D|\[\^
  ),
)

///|
fn maybe_multiline(re : RegExp) -> Bool {
  multiline_hint_re.matches(re.source())
}

///|
/// A match: its range and, for regexp queries, the raw JS match array.
priv struct Found {
  from : Pos
  to : Pos
  matched : JsVal?
}

///|
extern "js" fn exec_at(re : RegExp, s : String, last_index : Int32) -> JsVal =
  #|(r, s, i) => { r.lastIndex = i; return r.exec(s) }

///|
extern "js" fn match_index(m : JsVal) -> Int32 = "(m) => m.index"

///|
extern "js" fn match_text(m : JsVal) -> String = "(m) => m[0]"

///|
fn line_text(doc : Doc, n : Int32) -> String {
  doc.get_line(n).unwrap_or("")
}

///|
fn search_regexp_forward(doc : Doc, re : RegExp, start : Pos) -> Found? {
  let re = ensure_flags(re, "g")
  let mut ch = start.ch
  for line = start.line; line <= doc.last_line(); line = line + 1 {
    let string = line_text(doc, line)
    let m = exec_at(re, string, ch)
    if !m.is_nullish() {
      let idx = match_index(m)
      return Some({
        from: Pos::new(line, idx),
        to: Pos::new(line, idx + match_text(m).length()),
        matched: Some(m),
      })
    }
    ch = 0
  }
  None
}

///|
fn found_from_buffer(string : String, m : JsVal, start_line : Int32) -> Found {
  let idx = match_index(m)
  let before = @js.str_split(@js.str_slice(string, 0, idx), "\n")
  let inside = @js.str_split(match_text(m), "\n")
  let start_line = start_line + before.length() - 1
  let start_ch = before[before.length() - 1].length()
  {
    from: Pos::new(start_line, start_ch),
    to: Pos::new(
      start_line + inside.length() - 1,
      if inside.length() == 1 {
        start_ch + inside[0].length()
      } else {
        inside[inside.length() - 1].length()
      },
    ),
    matched: Some(m),
  }
}

///|
fn search_regexp_forward_multiline(
  doc : Doc,
  re : RegExp,
  start : Pos,
) -> Found? {
  if !maybe_multiline(re) {
    return search_regexp_forward(doc, re, start)
  }
  let re = ensure_flags(re, "gm")
  let mut string : String? = None
  let mut chunk = 1
  let last = doc.last_line()
  let mut line = start.line
  while line <= last {
    // This grows the search buffer in exponentially-sized chunks between
    // matches, so that nearby matches are fast and don't require
    // concatenating the whole document, while limiting the retries.
    for i = 0; i < chunk; i = i + 1 {
      if line > last {
        break
      }
      let cur = line_text(doc, line)
      line += 1
      string = Some(
        match string {
          None => cur
          Some(s) => s + "\n" + cur
        },
      )
    }
    chunk = chunk * 2
    let s = string.unwrap_or("")
    let m = exec_at(re, s, start.ch)
    if !m.is_nullish() {
      return Some(found_from_buffer(s, m, start.line))
    }
  }
  None
}

///|
fn last_match_in(string : String, re : RegExp, end_margin : Int32) -> JsVal? {
  let mut found : JsVal? = None
  let mut from = 0
  while from <= string.length() {
    let m = exec_at(re, string, from)
    if m.is_nullish() {
      break
    }
    let end = match_index(m) + match_text(m).length()
    if end > string.length() - end_margin {
      break
    }
    match found {
      Some(f) if end <= match_index(f) + match_text(f).length() => ()
      _ => found = Some(m)
    }
    from = match_index(m) + 1
  }
  found
}

///|
fn search_regexp_backward(doc : Doc, re : RegExp, start : Pos) -> Found? {
  let re = ensure_flags(re, "g")
  let mut ch = start.ch
  for line = start.line; line >= doc.first_line(); line = line - 1 {
    let string = line_text(doc, line)
    match
      last_match_in(string, re, if ch < 0 { 0 } else { string.length() - ch }) {
      Some(m) => {
        let idx = match_index(m)
        return Some({
          from: Pos::new(line, idx),
          to: Pos::new(line, idx + match_text(m).length()),
          matched: Some(m),
        })
      }
      None => ()
    }
    ch = -1
  }
  None
}

///|
fn search_regexp_backward_multiline(
  doc : Doc,
  re : RegExp,
  start : Pos,
) -> Found? {
  if !maybe_multiline(re) {
    return search_regexp_backward(doc, re, start)
  }
  let re = ensure_flags(re, "gm")
  let mut string : String? = None
  let mut chunk_size = 1
  let end_margin = line_text(doc, start.line).length() - start.ch
  let first = doc.first_line()
  let mut line = start.line
  while line >= first {
    for i = 0; i < chunk_size && line >= first; i = i + 1 {
      let cur = line_text(doc, line)
      line -= 1
      string = Some(
        match string {
          None => cur
          Some(s) => cur + "\n" + s
        },
      )
    }
    chunk_size *= 2
    let s = string.unwrap_or("")
    match last_match_in(s, re, end_margin) {
      Some(m) => return Some(found_from_buffer(s, m, line + 1))
      None => ()
    }
  }
  None
}

///|
extern "js" fn normalize_nfd(s : String) -> String =
  #|(s) => String.prototype.normalize ? s.normalize("NFD") : s

///|
fn fold_str(s : String, case_fold : Bool) -> String {
  let n = normalize_nfd(s)
  if case_fold {
    @js.to_lower(n)
  } else {
    n
  }
}

///|
/// Maps a position in a case-folded line back to a position in the
/// original line (compensating for codepoints increasing in number during
/// folding).
fn adjust_pos(
  orig : String,
  folded : String,
  pos : Int32,
  case_fold : Bool,
) -> Int32 {
  if orig.length() == folded.length() {
    return pos
  }
  let mut min = 0
  let mut max = pos +
    (if orig.length() > folded.length() {
      orig.length() - folded.length()
    } else {
      0
    })
  while true {
    if min == max {
      return min
    }
    let mid = (min + max) >> 1
    let len = fold_str(@js.str_slice(orig, 0, mid), case_fold).length()
    if len == pos {
      return mid
    } else if len > pos {
      max = mid
    } else {
      min = mid + 1
    }
  }
  min
}

///|
let line_break_re : RegExp = RegExp::new("\\r|\\n\\r?")

///|
fn slice_from(s : String, start : Int32) -> String {
  @js.str_slice(s, start, s.length())
}

///|
fn search_string_forward(
  doc : Doc,
  query : String,
  start : Pos,
  case_fold : Bool,
) -> Found? {
  // Empty string would match anything and never progress, so we define it
  // to match nothing instead.
  if query.length() == 0 {
    return None
  }
  let lines = line_break_re.split(fold_str(query, case_fold))
  let mut ch = start.ch
  let last = doc.last_line() + 1 - lines.length()
  for line = start.line; line <= last; line = line + 1 {
    let orig = slice_from(line_text(doc, line), ch)
    let string = fold_str(orig, case_fold)
    let line_ch = ch
    ch = 0
    if lines.length() == 1 {
      let found = @js.str_index_of(string, lines[0], 0)
      if found == -1 {
        continue
      }
      return Some({
        from: Pos::new(
          line,
          adjust_pos(orig, string, found, case_fold) + line_ch,
        ),
        to: Pos::new(
          line,
          adjust_pos(orig, string, found + lines[0].length(), case_fold) +
          line_ch,
        ),
        matched: None,
      })
    } else {
      let cut_from = string.length() - lines[0].length()
      if slice_from(string, cut_from) != lines[0] {
        continue
      }
      let mut ok = true
      for i = 1; i < lines.length() - 1; i = i + 1 {
        if fold_str(line_text(doc, line + i), case_fold) != lines[i] {
          ok = false
          break
        }
      }
      if !ok {
        continue
      }
      let end = line_text(doc, line + lines.length() - 1)
      let end_string = fold_str(end, case_fold)
      let last_line = lines[lines.length() - 1]
      if @js.str_slice(end_string, 0, last_line.length()) != last_line {
        continue
      }
      return Some({
        from: Pos::new(
          line,
          adjust_pos(orig, string, cut_from, case_fold) + line_ch,
        ),
        to: Pos::new(
          line + lines.length() - 1,
          adjust_pos(end, end_string, last_line.length(), case_fold),
        ),
        matched: None,
      })
    }
  }
  None
}

///|
fn search_string_backward(
  doc : Doc,
  query : String,
  start : Pos,
  case_fold : Bool,
) -> Found? {
  if query.length() == 0 {
    return None
  }
  let lines = line_break_re.split(fold_str(query, case_fold))
  let mut ch = start.ch
  let first = doc.first_line() - 1 + lines.length()
  for line = start.line; line >= first; line = line - 1 {
    let mut orig = line_text(doc, line)
    if ch > -1 {
      orig = @js.str_slice(orig, 0, ch)
    }
    ch = -1
    let string = fold_str(orig, case_fold)
    if lines.length() == 1 {
      let found = @js.str_last_index_of(string, lines[0], string.length())
      if found == -1 {
        continue
      }
      return Some({
        from: Pos::new(line, adjust_pos(orig, string, found, case_fold)),
        to: Pos::new(
          line,
          adjust_pos(orig, string, found + lines[0].length(), case_fold),
        ),
        matched: None,
      })
    } else {
      let last_line = lines[lines.length() - 1]
      if @js.str_slice(string, 0, last_line.length()) != last_line {
        continue
      }
      let start_line = line - lines.length() + 1
      let mut ok = true
      for i = 1; i < lines.length() - 1; i = i + 1 {
        if fold_str(line_text(doc, start_line + i), case_fold) != lines[i] {
          ok = false
          break
        }
      }
      if !ok {
        continue
      }
      let top = line_text(doc, line + 1 - lines.length())
      let top_string = fold_str(top, case_fold)
      if slice_from(top_string, top_string.length() - lines[0].length()) !=
        lines[0] {
        continue
      }
      return Some({
        from: Pos::new(
          line + 1 - lines.length(),
          adjust_pos(
            top,
            top_string,
            top.length() - lines[0].length(),
            case_fold,
          ),
        ),
        to: Pos::new(
          line,
          adjust_pos(orig, string, last_line.length(), case_fold),
        ),
        matched: None,
      })
    }
  }
  None
}

///|
/// What a search cursor looks for.
pub(all) enum Query {
  /// A literal string, optionally case-insensitive.
  Text(String, case_fold~ : Bool)
  /// A regular expression; `multiline` (the default) lets matches span
  /// lines when the regexp may match line breaks.
  Pattern(RegExp, multiline~ : Bool)
}

///|
/// A cursor over the matches of a query in a document.
pub struct SearchCursor {
  doc : Doc
  query : Query
  mut at_occurrence : Bool
  mut after_empty_match : Bool
  mut pos_from : Pos
  mut pos_to : Pos
  mut matched : JsVal?
}

///|
/// Create a search cursor starting at `pos` (default: the document start).
#alias(new, pending_deprecated="Use `SearchCursor(...)` instead")
pub fn SearchCursor::SearchCursor(
  doc : Doc,
  query : Query,
  pos? : Pos,
) -> SearchCursor {
  let pos = match pos {
    Some(p) => doc.clip_pos(p)
    None => Pos::new(0, 0)
  }
  let query = match query {
    Pattern(re, multiline~) => Pattern(ensure_flags(re, "gm"), multiline~)
    q => q
  }
  {
    doc,
    query,
    at_occurrence: false,
    after_empty_match: false,
    pos_from: pos,
    pos_to: pos,
    matched: None,
  }
}

///|
fn SearchCursor::matches(
  self : SearchCursor,
  reverse : Bool,
  pos : Pos,
) -> Found? {
  match self.query {
    Text(q, case_fold~) =>
      if reverse {
        search_string_backward(self.doc, q, pos, case_fold)
      } else {
        search_string_forward(self.doc, q, pos, case_fold)
      }
    Pattern(re, multiline~) =>
      match (multiline, reverse) {
        (true, true) => search_regexp_backward_multiline(self.doc, re, pos)
        (true, false) => search_regexp_forward_multiline(self.doc, re, pos)
        (false, true) => search_regexp_backward(self.doc, re, pos)
        (false, false) => search_regexp_forward(self.doc, re, pos)
      }
  }
}

///|
/// Move to the next (or, with `reverse`, previous) match. Returns whether
/// one was found.
pub fn SearchCursor::find(self : SearchCursor, reverse : Bool) -> Bool {
  let mut head = self.doc.clip_pos(
    if reverse {
      self.pos_from
    } else {
      self.pos_to
    },
  )
  if self.after_empty_match && self.at_occurrence {
    // do not return the same 0 width match twice
    let mut line = head.line
    let mut ch = head.ch
    if reverse {
      ch -= 1
      if ch < 0 {
        line -= 1
        ch = line_text(self.doc, line).length()
      }
    } else {
      ch += 1
      if ch > line_text(self.doc, line).length() {
        ch = 0
        line += 1
      }
    }
    head = Pos::new(line, ch)
    if @selection.cmp(head, self.doc.clip_pos(head)) != 0 {
      self.at_occurrence = false
      return false
    }
  }
  let result = self.matches(reverse, head)
  self.after_empty_match = match result {
    Some(r) => @selection.cmp(r.from, r.to) == 0
    None => false
  }
  match result {
    Some(r) => {
      self.pos_from = r.from
      self.pos_to = r.to
      self.matched = r.matched
      self.at_occurrence = true
      true
    }
    None => {
      let end = Pos::new(
        if reverse {
          self.doc.first_line()
        } else {
          self.doc.last_line() + 1
        },
        0,
      )
      self.pos_from = end
      self.pos_to = end
      self.matched = None
      self.at_occurrence = false
      false
    }
  }
}

///|
pub fn SearchCursor::find_next(self : SearchCursor) -> Bool {
  self.find(false)
}

///|
pub fn SearchCursor::find_previous(self : SearchCursor) -> Bool {
  self.find(true)
}

///|
/// The start of the current match.
pub fn SearchCursor::from(self : SearchCursor) -> Pos? {
  if self.at_occurrence {
    Some(self.pos_from)
  } else {
    None
  }
}

///|
/// The end of the current match.
pub fn SearchCursor::to(self : SearchCursor) -> Pos? {
  if self.at_occurrence {
    Some(self.pos_to)
  } else {
    None
  }
}

///|
/// The raw JS match array of the current regexp match.
pub fn SearchCursor::match_array(self : SearchCursor) -> JsVal? {
  self.matched
}

///|
/// A group of the current regexp match.
pub fn SearchCursor::match_group(self : SearchCursor, i : Int32) -> String? {
  match self.matched {
    Some(m) => {
      let g = m.index(i)
      if g.is_nullish() {
        None
      } else {
        Some(g.as_string())
      }
    }
    None => None
  }
}

///|
/// Replace the current match.
pub fn SearchCursor::replace(
  self : SearchCursor,
  new_text : String,
  origin? : String,
) -> Unit {
  if !self.at_occurrence {
    return
  }
  let lines = @model.split_lines_auto(new_text)
  self.doc.replace_range(
    lines.join(self.doc.line_separator()),
    self.pos_from,
    to=self.pos_to,
    origin?,
  )
  self.pos_to = Pos::new(
    self.pos_from.line + lines.length() - 1,
    lines[lines.length() - 1].length() +
    (if lines.length() == 1 { self.pos_from.ch } else { 0 }),
  )
}

///|
/// A search cursor over an editor's document.
pub fn get_search_cursor(
  cm : @core.Editor,
  query : Query,
  pos? : Pos,
) -> SearchCursor {
  SearchCursor::new(cm.get_doc(), query, pos?)
}

///|
/// Select all matches of the query between the selection's start and end.
pub fn select_matches(cm : @core.Editor, query : Query) -> Unit {
  let ranges = []
  let cur = get_search_cursor(
    cm,
    query,
    pos=cm.get_doc().get_cursor(which="from"),
  )
  while cur.find_next() {
    if @selection.cmp(cur.to().unwrap(), cm.get_doc().get_cursor(which="to")) >
      0 {
      break
    }
    ranges.push(@selection.Range::new(cur.from().unwrap(), cur.to().unwrap()))
  }
  if ranges.length() > 0 {
    cm.get_doc().set_selections(ranges, primary=0)
  }
}
