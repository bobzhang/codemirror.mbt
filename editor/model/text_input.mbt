// Committed text input: typed or pasted text replacing every selection.

///|
/// Text the host last copied or cut, so that pasting it back can be told
/// apart: one piece per selection it came from, and whether it was whole
/// lines (copied with nothing selected).
pub(all) struct CopiedText {
  text : Array[String]
  line_wise : Bool
}

///|
/// The whole lines under the cursors, for copying or cutting with nothing
/// selected: each line's text with its line break, and its range.
pub fn copyable_ranges(doc : Doc) -> (Array[String], Array[Range]) {
  let text = []
  let ranges = []
  for r in doc.sel.ranges {
    let line = r.head.line
    let line_range = Range::new(Pos::new(line, 0), Pos::new(line + 1, 0))
    ranges.push(line_range)
    text.push(doc.get_range(line_range.anchor, line_range.head))
  }
  (text, ranges)
}

///|
/// Insert `inserted` into every range of `sel` (CodeMirror's
/// `applyTextInput`, without its host parts), last range first, each as one
/// change with `origin`; `on_change` sees each change as requested (even if
/// a change filter then altered or cancelled it).
///
/// Positions are clipped to the document. For an empty range, `deleted`
/// code units before the cursor (as many as there are) are replaced too, in
/// the selection's coordinates as upstream does (so deletions that overlap
/// a neighbouring cursor's reach past it); failing that, in `overwrite` mode (when not pasting; read for each
/// range, as a change handler may toggle it), as many
/// characters after the cursor as the last inserted line has, up to the end
/// of the line; failing that, a paste of `copied` whole lines goes in at the
/// start of the line.
///
/// When pasting into several ranges: the text of `copied`, if that is what
/// is pasted, goes one piece per range (cycling) when the range count is a
/// multiple of the piece count; otherwise, with `lines_per_selection`, a
/// paste with one line per range goes one line per range.
///
/// Runs in the document host's operation, starting one if needed, so that
/// the changes form one history event. (A document without a host has no
/// operations: there, only typed input merges, by time.)
pub fn apply_text_input(
  doc : Doc,
  inserted : String,
  sel : Selection,
  origin : String,
  deleted~ : Int32 = 0,
  paste~ : Bool = false,
  overwrite~ : () -> Bool = () => false,
  copied~ : CopiedText? = None,
  lines_per_selection~ : Bool = true,
  on_change~ : (ChangeObj) -> Unit = _ => (),
) -> Unit {
  doc.ensure_operation(() => {
    apply_text_input_in_op(
      doc, inserted, sel, origin, deleted, paste, overwrite, copied, lines_per_selection,
      on_change,
    )
  })
}

///|
fn apply_text_input_in_op(
  doc : Doc,
  inserted : String,
  sel : Selection,
  origin : String,
  deleted : Int32,
  paste : Bool,
  overwrite : () -> Bool,
  copied : CopiedText?,
  lines_per_selection : Bool,
  on_change : (ChangeObj) -> Unit,
) -> Unit {
  // An empty copied list is no copy.
  let copied = match copied {
    Some(c) if c.text.is_empty() => None
    c => c
  }
  let text_lines = split_lines_auto(inserted)
  let mut multi_paste : Array[Array[String]]? = None
  if paste && sel.ranges.length() > 1 {
    match copied {
      Some(c) if c.text.join("\n") == inserted =>
        if sel.ranges.length() % c.text.length() == 0 {
          multi_paste = Some(c.text.map(t => doc.split_lines(t)))
        }
      _ =>
        if text_lines.length() == sel.ranges.length() && lines_per_selection {
          multi_paste = Some(text_lines.map(l => [l]))
        }
    }
  }
  for i = sel.ranges.length() - 1; i >= 0; i = i - 1 {
    let range = sel.ranges[i]
    // Within the document, so the history records where the text went.
    let mut from = clip_pos(doc, range.from())
    let mut to = clip_pos(doc, range.to())
    if range.empty() {
      if deleted > 0 {
        // Never past the start of the line (a host's count may exceed it).
        from = Pos::new(from.line, (from.ch - deleted).max(0))
      } else if !paste && overwrite() {
        let last = text_lines[text_lines.length() - 1].length()
        to = Pos::new(
          to.line,
          get_line(doc, to.line).text.length().min(to.ch + last),
        )
      } else if paste &&
        copied is Some(c) &&
        c.line_wise &&
        c.text.join("\n") == text_lines.join("\n") {
        from = Pos::new(from.line, 0)
        to = from
      }
    }
    let change = ChangeObj::new(
      from,
      to,
      match multi_paste {
        Some(mp) => mp[i % mp.length()]
        None => text_lines
      },
      origin~,
    )
    make_change(doc, change)
    on_change(change)
  }
}
