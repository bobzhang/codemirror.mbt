// TEXTMARKER SPANS

///|
let saw_read_only_spans : Ref[Bool] = { val: false, }

///|
let collapsed_spans_seen : Ref[Bool] = { val: false, }

///|
/// Whether any document has had a collapsed marker, which makes lines hidden
/// or joined. Until then, the visual-line queries can skip the span scan.
pub fn saw_collapsed_spans() -> Bool {
  collapsed_spans_seen.val
}

///|
fn get_marked_span_for(
  spans : Array[MarkedSpan]?,
  marker : TextMarker,
) -> MarkedSpan? {
  match spans {
    Some(spans) =>
      for span in spans {
        if physical_equal(span.marker, marker) {
          return Some(span)
        }
      }
    None => ()
  }
  None
}

///|
/// Remove a span from an array, returning None if no spans are left.
fn remove_marked_span(
  spans : Array[MarkedSpan],
  span : MarkedSpan,
) -> Array[MarkedSpan]? {
  let r = spans.filter(s => !physical_equal(s, span))
  if r.length() == 0 {
    None
  } else {
    Some(r)
  }
}

///|
fn add_marked_span(line : Line, span : MarkedSpan) -> Unit {
  line.marked_spans = Some(
    match line.marked_spans {
      Some(spans) => {
        let c = spans.copy()
        c.push(span)
        c
      }
      None => [span]
    },
  )
  span.marker.attach_line(line)
}

///|
fn marked_spans_before(
  old : Array[MarkedSpan]?,
  start_ch : Int32,
  is_insert : Bool,
) -> Array[MarkedSpan]? {
  guard old is Some(old) else { return None }
  let nw = []
  for span in old {
    let marker = span.marker
    let starts_before = match span.from {
      None => true
      Some(f) =>
        if marker.opts.inclusive_left {
          f <= start_ch
        } else {
          f < start_ch
        }
    }
    if starts_before ||
      (
        span.from == Some(start_ch) &&
        marker.type_ == "bookmark" &&
        (!is_insert || !marker.opts.insert_left)
      ) {
      let ends_after = match span.to {
        None => true
        Some(t) =>
          if marker.opts.inclusive_right {
            t >= start_ch
          } else {
            t > start_ch
          }
      }
      nw.push({
        marker,
        from: span.from,
        to: if ends_after {
          None
        } else {
          span.to
        },
      })
    }
  }
  if nw.length() == 0 {
    None
  } else {
    Some(nw)
  }
}

///|
fn marked_spans_after(
  old : Array[MarkedSpan]?,
  end_ch : Int32,
  is_insert : Bool,
) -> Array[MarkedSpan]? {
  guard old is Some(old) else { return None }
  let nw = []
  for span in old {
    let marker = span.marker
    let ends_after = match span.to {
      None => true
      Some(t) =>
        if marker.opts.inclusive_right {
          t >= end_ch
        } else {
          t > end_ch
        }
    }
    if ends_after ||
      (
        span.from == Some(end_ch) &&
        marker.type_ == "bookmark" &&
        (!is_insert || marker.opts.insert_left)
      ) {
      let starts_before = match span.from {
        None => true
        Some(f) =>
          if marker.opts.inclusive_left {
            f <= end_ch
          } else {
            f < end_ch
          }
      }
      nw.push({
        marker,
        from: if starts_before {
          None
        } else {
          span.from.map(f => f - end_ch)
        },
        to: span.to.map(t => t - end_ch),
      })
    }
  }
  if nw.length() == 0 {
    None
  } else {
    Some(nw)
  }
}

///|
/// Given a change object, compute the new set of marker spans that cover
/// the line in which the change took place. Returns an array with one
/// element for each line in (after) the change.
fn stretch_spans_over_change(
  doc : Doc,
  change : ChangeObj,
) -> Array[Array[MarkedSpan]?]? {
  if change.full {
    return None
  }
  let old_first = if is_line(doc, change.from.line) {
    get_line(doc, change.from.line).marked_spans
  } else {
    None
  }
  let old_last = if is_line(doc, change.to.line) {
    get_line(doc, change.to.line).marked_spans
  } else {
    None
  }
  if old_first is None && old_last is None {
    return None
  }
  let start_ch = change.from.ch
  let end_ch = change.to.ch
  let is_insert = cmp(change.from, change.to) == 0
  // Get the spans that 'stick out' on both sides
  let mut first = marked_spans_before(old_first, start_ch, is_insert)
  let mut last = marked_spans_after(old_last, end_ch, is_insert)

  // Next, merge those two ends
  let same_line = change.text.length() == 1
  let offset = lst(change.text).length() +
    (if same_line { start_ch } else { 0 })
  match first {
    Some(first) =>
      // Fix up .to properties of first
      for span in first {
        if span.to is None {
          match get_marked_span_for(last, span.marker) {
            None => span.to = Some(start_ch)
            Some(found) =>
              if same_line {
                span.to = found.to.map(t => t + offset)
              }
          }
        }
      }
    None => ()
  }
  match last {
    Some(l) =>
      // Fix up .from in last (or move them into first in case of sameLine)
      for span in l {
        if span.to is Some(t) {
          span.to = Some(t + offset)
        }
        match span.from {
          None =>
            if get_marked_span_for(first, span.marker) is None {
              span.from = Some(offset)
              if same_line {
                match first {
                  Some(f) => f.push(span)
                  None => first = Some([span])
                }
              }
            }
          Some(f) => {
            span.from = Some(f + offset)
            if same_line {
              match first {
                Some(f) => f.push(span)
                None => first = Some([span])
              }
            }
          }
        }
      }
    None => ()
  }
  // Make sure we didn't create any zero-length spans
  let first_cleared = match first {
    Some(f) => clear_empty_spans(f)
    None => None
  }
  let same_arrays = match (first, last) {
    (Some(a), Some(b)) => physical_equal(a, b)
    _ => false
  }
  if !same_arrays {
    last = match last {
      Some(l) => clear_empty_spans(l)
      None => None
    }
  } else {
    last = first_cleared
  }
  first = first_cleared
  let new_markers : Array[Array[MarkedSpan]?] = [first]
  if !same_line {
    // Fill gap with whole-line-spans
    let gap = change.text.length() - 2
    let mut gap_markers : Array[MarkedSpan]? = None
    if gap > 0 {
      match first {
        Some(f) =>
          for sp in f {
            if sp.to is None {
              let m = { marker: sp.marker, from: None, to: None, }
              match gap_markers {
                Some(g) => g.push(m)
                None => gap_markers = Some([m])
              }
            }
          }
        None => ()
      }
    }
    for _ in 0..<gap {
      new_markers.push(gap_markers)
    }
    new_markers.push(last)
  }
  Some(new_markers)
}

///|
/// Remove spans that are empty and don't have a clearWhenEmpty option of
/// false.
fn clear_empty_spans(spans : Array[MarkedSpan]) -> Array[MarkedSpan]? {
  let mut i = 0
  while i < spans.length() {
    let span = spans[i]
    if span.from is Some(f) &&
      span.to == Some(f) &&
      span.marker.opts.clear_when_empty {
      spans.remove(i) |> ignore
    } else {
      i += 1
    }
  }
  if spans.length() == 0 {
    None
  } else {
    Some(spans)
  }
}

///|
/// Used to 'clip' out readOnly ranges when making a change.
fn remove_read_only_ranges(
  doc : Doc,
  from : Pos,
  to : Pos,
) -> Array[(Pos, Pos)]? {
  let markers : Array[TextMarker] = []
  doc.iter_range(from.line, to.line + 1, line => {
    match line.marked_spans {
      Some(spans) =>
        for sp in spans {
          let mark = sp.marker
          if mark.opts.read_only && index_of_phys(markers, mark) == -1 {
            markers.push(mark)
          }
        }
      None => ()
    }
    false
  })
  if markers.length() == 0 {
    return None
  }
  let parts = [(from, to)]
  for mk in markers {
    guard mk.find_range() is Some((mfrom, mto)) else { continue }
    let mut j = 0
    while j < parts.length() {
      let (pfrom, pto) = parts[j]
      if cmp(pto, mfrom) < 0 || cmp(pfrom, mto) > 0 {
        j += 1
        continue
      }
      let new_parts = []
      let dfrom = cmp(pfrom, mfrom)
      let dto = cmp(pto, mto)
      if dfrom < 0 || (!mk.opts.inclusive_left && dfrom == 0) {
        new_parts.push((pfrom, mfrom))
      }
      if dto > 0 || (!mk.opts.inclusive_right && dto == 0) {
        new_parts.push((mto, pto))
      }
      parts.remove(j) |> ignore
      for k, p in new_parts {
        parts.insert(j + k, p)
      }
      j += new_parts.length()
    }
  }
  Some(parts)
}

///|
fn detach_marked_spans(line : Line) -> Unit {
  guard line.marked_spans is Some(spans) else { return }
  for s in spans {
    s.marker.detach_line(line)
  }
  line.marked_spans = None
}

///|
fn attach_marked_spans(line : Line, spans : Array[MarkedSpan]?) -> Unit {
  guard spans is Some(spans) else { return }
  for s in spans {
    s.marker.attach_line(line)
  }
  line.marked_spans = Some(spans)
}

///|
fn extra_left(marker : TextMarker) -> Int32 {
  if marker.opts.inclusive_left {
    -1
  } else {
    0
  }
}

///|
fn extra_right(marker : TextMarker) -> Int32 {
  if marker.opts.inclusive_right {
    1
  } else {
    0
  }
}

///|
/// Returns a number indicating which of two overlapping collapsed spans is
/// larger (and thus includes the other).
pub fn compare_collapsed_markers(a : TextMarker, b : TextMarker) -> Int32 {
  let len_diff = a.lines.length() - b.lines.length()
  if len_diff != 0 {
    return len_diff
  }
  let (a_from, a_to) = a.find_range().unwrap()
  let (b_from, b_to) = b.find_range().unwrap()
  let mut from_cmp = cmp(a_from, b_from)
  if from_cmp == 0 {
    from_cmp = extra_left(a) - extra_left(b)
  }
  if from_cmp != 0 {
    return -from_cmp
  }
  let mut to_cmp = cmp(a_to, b_to)
  if to_cmp == 0 {
    to_cmp = extra_right(a) - extra_right(b)
  }
  if to_cmp != 0 {
    return to_cmp
  }
  b.id - a.id
}

///|
fn collapsed_span_at_side(line : Line, start : Bool) -> TextMarker? {
  if !collapsed_spans_seen.val {
    return None
  }
  guard line.marked_spans is Some(sps) else { return None }
  let mut found : TextMarker? = None
  for sp in sps {
    if sp.marker.opts.collapsed &&
      (if start { sp.from } else { sp.to }) is None &&
      (match found {
        None => true
        Some(f) => compare_collapsed_markers(f, sp.marker) < 0
      }) {
      found = Some(sp.marker)
    }
  }
  found
}

///|
fn collapsed_span_at_start(line : Line) -> TextMarker? {
  collapsed_span_at_side(line, true)
}

///|
fn collapsed_span_at_end(line : Line) -> TextMarker? {
  collapsed_span_at_side(line, false)
}

///|
pub fn collapsed_span_around(line : Line, ch : Int32) -> TextMarker? {
  if !collapsed_spans_seen.val {
    return None
  }
  guard line.marked_spans is Some(sps) else { return None }
  let mut found : TextMarker? = None
  for sp in sps {
    if sp.marker.opts.collapsed &&
      (match sp.from {
        None => true
        Some(f) => f < ch
      }) &&
      (match sp.to {
        None => true
        Some(t) => t > ch
      }) &&
      (match found {
        None => true
        Some(f) => compare_collapsed_markers(f, sp.marker) < 0
      }) {
      found = Some(sp.marker)
    }
  }
  found
}

///|
/// Test whether there exists a collapsed span that partially overlaps
/// (covers the start or end, but not both) of a new span.
fn conflicting_collapsed_range(
  doc : Doc,
  line_no : Int32,
  from : Pos,
  to : Pos,
  marker : TextMarker,
) -> Bool {
  let line = get_line(doc, line_no)
  if !collapsed_spans_seen.val {
    return false
  }
  guard line.marked_spans is Some(sps) else { return false }
  for sp in sps {
    if !sp.marker.opts.collapsed {
      continue
    }
    guard sp.marker.find_range() is Some((ffrom, fto)) else { continue }
    let mut from_cmp = cmp(ffrom, from)
    if from_cmp == 0 {
      from_cmp = extra_left(sp.marker) - extra_left(marker)
    }
    let mut to_cmp = cmp(fto, to)
    if to_cmp == 0 {
      to_cmp = extra_right(sp.marker) - extra_right(marker)
    }
    if (from_cmp >= 0 && to_cmp <= 0) || (from_cmp <= 0 && to_cmp >= 0) {
      continue
    }
    let incl = sp.marker.opts.inclusive_right && marker.opts.inclusive_left
    if (
        from_cmp <= 0 &&
        (if incl { cmp(fto, from) >= 0 } else { cmp(fto, from) > 0 })
      ) ||
      (
        from_cmp >= 0 &&
        (if incl { cmp(ffrom, to) <= 0 } else { cmp(ffrom, to) < 0 })
      ) {
      return true
    }
  }
  false
}

///|
/// Find the start of the visual line that the given line is part of.
pub fn visual_line(line : Line) -> Line {
  let mut line = line
  while collapsed_span_at_start(line) is Some(merged) {
    line = merged.find_line_obj(-1).unwrap().0
  }
  line
}

///|
pub fn visual_line_end(line : Line) -> Line {
  let mut line = line
  while collapsed_span_at_end(line) is Some(merged) {
    line = merged.find_line_obj(1).unwrap().0
  }
  line
}

///|
/// Returns the logical lines that continue the visual line started by the
/// argument, or None.
pub fn visual_line_continued(line : Line) -> Array[Line]? {
  let mut line = line
  let lines = []
  while collapsed_span_at_end(line) is Some(merged) {
    line = merged.find_line_obj(1).unwrap().0
    lines.push(line)
  }
  if lines.length() == 0 {
    None
  } else {
    Some(lines)
  }
}

///|
/// Get the line number of the start of the visual line that the given line
/// number is part of.
pub fn visual_line_no(doc : Doc, line_n : Int32) -> Int32 {
  let line = get_line(doc, line_n)
  let vis = visual_line(line)
  if physical_equal(line, vis) {
    line_n
  } else {
    line_no_(vis)
  }
}

///|
/// Get the line number of the start of the next visual line after the
/// given line.
pub fn visual_line_end_no(doc : Doc, line_n : Int32) -> Int32 {
  if line_n > doc.last_line() {
    return line_n
  }
  let mut line = get_line(doc, line_n)
  if !line_is_hidden(doc, line) {
    return line_n
  }
  while collapsed_span_at_end(line) is Some(merged) {
    line = merged.find_line_obj(1).unwrap().0
  }
  line_no_(line) + 1
}

///|
/// Whether a collapsed marker shows a replacement (a widget, or replacement
/// text), which keeps the line it covers shown (upstream's widgetNode).
fn has_replacement(marker : TextMarker) -> Bool {
  marker.opts.widget_node is Some(_) || marker.opts.replaced_text is Some(_)
}

///|
/// Compute whether a line is hidden.
pub fn line_is_hidden(doc : Doc, line : Line) -> Bool {
  if !collapsed_spans_seen.val {
    return false
  }
  guard line.marked_spans is Some(sps) else { return false }
  for sp in sps {
    if !sp.marker.opts.collapsed {
      continue
    }
    if sp.from is None {
      return true
    }
    if has_replacement(sp.marker) {
      continue
    }
    if sp.from == Some(0) &&
      sp.marker.opts.inclusive_left &&
      line_is_hidden_inner(doc, line, sp) {
      return true
    }
  }
  false
}

///|
fn line_is_hidden_inner(doc : Doc, line : Line, span : MarkedSpan) -> Bool {
  if span.to is None {
    let (end_line, _) = span.marker.find_line_obj(1).unwrap()
    match get_marked_span_for(end_line.marked_spans, span.marker) {
      Some(sp) => return line_is_hidden_inner(doc, end_line, sp)
      None => return false
    }
  }
  if span.marker.opts.inclusive_right && span.to == Some(line.text.length()) {
    return true
  }
  guard line.marked_spans is Some(sps) else { return false }
  for sp in sps {
    if sp.marker.opts.collapsed &&
      !has_replacement(sp.marker) &&
      sp.from == span.to &&
      (sp.to is None || sp.to != span.from) &&
      (sp.marker.opts.inclusive_left || span.marker.opts.inclusive_right) &&
      line_is_hidden_inner(doc, line, sp) {
      return true
    }
  }
  false
}

///|
/// Find the height above the given line.
pub fn height_at_line(line_obj : Line) -> Double {
  let line_obj = visual_line(line_obj)
  let mut h = 0.0
  guard line_obj.parent is Some(chunk) else { return 0.0 }
  for line in chunk.lines {
    if physical_equal(line, line_obj) {
      break
    }
    h += line.height
  }
  let mut chunk = chunk
  while chunk.parent is Some(p) {
    for cur in p.children {
      if physical_equal(cur, chunk) {
        break
      }
      h += cur.height
    }
    chunk = p
  }
  h
}

///|
/// A piece of a visual line, as upstream's insertLineContent lays it out:
/// a line's text between two offsets, or a collapsed range (shown by its
/// replacement, if it has one).
pub(all) enum VisualPiece {
  Shown(Line, Int32, Int32)
  Collapsed(TextMarker)
}

///|
/// The pieces of the visual line `line` is on, in order: from its start,
/// each line's text up to the outermost collapsed range starting there,
/// that range, and on from where it ends (on its line, or a later one).
pub fn visual_pieces(line : Line) -> Array[VisualPiece] {
  let out = []
  let mut cur = visual_line(line)
  let mut pos = 0
  // Collapsed ranges of no length already placed at `pos` (each once, as
  // upstream places them before moving past the position).
  let placed : Array[TextMarker] = []
  while true {
    // The outermost collapsed range starting on `cur` at or after `pos`.
    let mut best : MarkedSpan? = None
    match cur.marked_spans {
      Some(sps) =>
        for sp in sps {
          guard sp.marker.opts.collapsed && sp.from is Some(f) && f >= pos else {
            continue
          }
          if sp.to == sp.from &&
            placed.iter().any(m => physical_equal(m, sp.marker)) {
            continue
          }
          match best {
            Some({ from: Some(bf), .. } as b) if bf < f ||
              (bf == f && compare_collapsed_markers(b.marker, sp.marker) >= 0) =>
              ()
            _ => best = Some(sp)
          }
        }
      None => ()
    }
    match best {
      None => {
        out.push(Shown(cur, pos, cur.text.length()))
        break
      }
      Some(sp) => {
        let from = sp.from.unwrap()
        out.push(Shown(cur, pos, from))
        out.push(Collapsed(sp.marker))
        if from != pos {
          placed.clear()
        }
        match sp.to {
          Some(t) if t == from => {
            pos = t
            placed.push(sp.marker)
          }
          Some(t) => {
            pos = t
            placed.clear()
          }
          None => {
            let (_, to) = sp.marker.find_line_range().unwrap()
            cur = to.0
            pos = to.1
            placed.clear()
          }
        }
      }
    }
  }
  out
}

///|
/// The text a line shows: its visual line's, joined across the collapsed
/// ranges in it (the text `line_length` counts; replacements not included),
/// or none when it is folded into another line.
pub fn visible_text(line : Line) -> String {
  if line.height == 0.0 {
    return ""
  }
  let out = StringBuilder()
  for piece in visual_pieces(line) {
    match piece {
      Shown(l, from, to) =>
        out.write_string(l.text.unsafe_view(start=from, end=to).to_owned())
      Collapsed(_) => ()
    }
  }
  out.to_string()
}

///|
/// Compute the character length of a line, taking into account collapsed
/// ranges that might hide parts, and join other lines onto it.
pub fn line_length(line : Line) -> Int32 {
  if line.height == 0.0 {
    return 0
  }
  let mut len = line.text.length()
  let mut cur = line
  while collapsed_span_at_start(cur) is Some(merged) {
    let (from, to) = merged.find_line_range().unwrap()
    cur = from.0
    len += from.1 - to.1
  }
  cur = line
  while collapsed_span_at_end(cur) is Some(merged) {
    let (from, to) = merged.find_line_range().unwrap()
    len -= cur.text.length() - from.1
    cur = to.0
    len += cur.text.length() - to.1
  }
  len
}
