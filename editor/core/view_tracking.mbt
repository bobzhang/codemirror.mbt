// Updates the display.view data structure for changes to the document.

///|
/// Register a change to the document. From and to are in pre-change
/// coordinates. Lendiff is the amount of lines added or subtracted by the
/// change.
fn reg_change(
  cm : Editor,
  from? : Int32,
  to? : Int32,
  lendiff~ : Int32 = 0,
) -> Unit {
  let from = from.unwrap_or(cm.doc.first)
  let to = to.unwrap_or(cm.doc.first + cm.doc.size())
  let display = cm.display
  if lendiff != 0 &&
    to < display.view_to &&
    (match display.update_line_numbers {
      None => true
      Some(u) => u > from
    }) {
    display.update_line_numbers = Some(from)
  }
  cm.cur_op.unwrap().view_changed = true
  if from >= display.view_to {
    // Change after
    if saw_collapsed_spans.val && visual_line_no(cm.doc, from) < display.view_to {
      reset_view(cm)
    }
  } else if to <= display.view_from {
    // Change before
    if saw_collapsed_spans.val &&
      visual_line_end_no(cm.doc, to + lendiff) > display.view_from {
      reset_view(cm)
    } else {
      display.view_from += lendiff
      display.view_to += lendiff
    }
  } else if from <= display.view_from && to >= display.view_to {
    // Full overlap
    reset_view(cm)
  } else if from <= display.view_from {
    // Top overlap
    match view_cutting_point(cm, to, to + lendiff, 1) {
      Some((index, line_n)) => {
        display.view = display.view[index:].to_owned()
        display.view_from = line_n
        display.view_to += lendiff
      }
      None => reset_view(cm)
    }
  } else if to >= display.view_to {
    // Bottom overlap
    match view_cutting_point(cm, from, from, -1) {
      Some((index, line_n)) => {
        display.view = display.view[0:index].to_owned()
        display.view_to = line_n
      }
      None => reset_view(cm)
    }
  } else {
    // Gap in the middle
    let cut_top = view_cutting_point(cm, from, from, -1)
    let cut_bot = view_cutting_point(cm, to, to + lendiff, 1)
    match (cut_top, cut_bot) {
      (Some((ti, tl)), Some((bi, bl))) => {
        let nv = display.view[0:ti].to_owned()
        for v in build_view_array(cm, tl, bl) {
          nv.push(v)
        }
        for v in display.view[bi:] {
          nv.push(v)
        }
        display.view = nv
        display.view_to += lendiff
      }
      _ => reset_view(cm)
    }
  }
  match display.external_measured {
    Some(ext) =>
      if to < ext.line_n {
        ext.line_n += lendiff
      } else if from < ext.line_n + ext.size {
        display.external_measured = None
      }
    None => ()
  }
}

///|
/// Register a change to a single line. Type must be one of "text",
/// "gutter", "class", "widget".
fn reg_line_change(cm : Editor, line : Int32, ty : String) -> Unit {
  cm.cur_op.unwrap().view_changed = true
  let display = cm.display
  match display.external_measured {
    Some(ext) =>
      if line >= ext.line_n && line < ext.line_n + ext.size {
        display.external_measured = None
      }
    None => ()
  }
  if line < display.view_from || line >= display.view_to {
    return
  }
  let idx = find_view_index(cm, line)
  if idx < 0 {
    return
  }
  let line_view = display.view[idx]
  if line_view.node is None {
    return
  }
  let arr = match line_view.changes {
    Some(a) => a
    None => {
      let a = []
      line_view.changes = Some(a)
      a
    }
  }
  if !arr.contains(ty) {
    arr.push(ty)
  }
}

///|
/// Clear the view.
fn reset_view(cm : Editor) -> Unit {
  cm.display.view_from = cm.doc.first
  cm.display.view_to = cm.doc.first
  cm.display.view = []
  cm.display.view_offset = 0.0
}

///|
fn view_cutting_point(
  cm : Editor,
  old_n : Int32,
  new_n : Int32,
  dir : Int32,
) -> (Int32, Int32)? {
  let mut index = find_view_index(cm, old_n)
  let view = cm.display.view
  if !saw_collapsed_spans.val || new_n == cm.doc.first + cm.doc.size() {
    return Some((index, new_n))
  }
  let mut old_n = old_n
  let mut new_n = new_n
  let mut n = cm.display.view_from
  for i in 0..<index {
    n += view[i].size
  }
  if n != old_n {
    let diff = if dir > 0 {
      if index == view.length() - 1 {
        return None
      }
      let d = n + view[index].size - old_n
      index += 1
      d
    } else {
      n - old_n
    }
    old_n += diff
    new_n += diff
  }
  while visual_line_no(cm.doc, new_n) != new_n {
    if index == (if dir < 0 { 0 } else { view.length() - 1 }) {
      return None
    }
    new_n += dir * view[index - (if dir < 0 { 1 } else { 0 })].size
    index += dir
  }
  Some((index, new_n))
}

///|
/// Force the view to cover a given range, adding empty view elements or
/// clipping off existing ones as needed.
fn adjust_view(cm : Editor, from : Int32, to : Int32) -> Unit {
  let display = cm.display
  let view = display.view
  if view.length() == 0 || from >= display.view_to || to <= display.view_from {
    display.view = build_view_array(cm, from, to)
    display.view_from = from
  } else {
    if display.view_from > from {
      let nv = build_view_array(cm, from, display.view_from)
      for v in display.view {
        nv.push(v)
      }
      display.view = nv
    } else if display.view_from < from {
      display.view = display.view[find_view_index(cm, from):].to_owned()
    }
    display.view_from = from
    if display.view_to < to {
      let nv = display.view.copy()
      for v in build_view_array(cm, display.view_to, to) {
        nv.push(v)
      }
      display.view = nv
    } else if display.view_to > to {
      display.view = display.view[0:find_view_index(cm, to)].to_owned()
    }
  }
  display.view_to = to
}

///|
/// Count the number of lines in the view whose DOM representation is out of
/// date (or nonexistent).
fn count_dirty_view(cm : Editor) -> Int32 {
  let mut dirty = 0
  for lv in cm.display.view {
    if !lv.hidden && (lv.node is None || lv.changes is Some(_)) {
      dirty += 1
    }
  }
  dirty
}
