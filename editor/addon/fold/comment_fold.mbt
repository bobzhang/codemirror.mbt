// Block comment folding (port of addon/fold/comment-fold.js).

///|
let comment_any_re : @js.RegExp = @js.RegExp::new("comment")

///|
/// Folds block comments (for modes that define them).
pub fn comment_finder(cm : Editor, start : Pos) -> FoldRange? {
  let mode = cm.get_mode_at(start)
  guard (mode.block_comment_start, mode.block_comment_end)
    is (Some(start_token), Some(end_token)) &&
    start_token != "" &&
    end_token != "" else {
    return None
  }
  let line = start.line
  let lt = line_text(cm, line)
  let type_at = (ch : Int32) => {
    cm.get_token_type_at(Pos::new(line, ch)).unwrap_or("null")
  }
  let mut start_ch = 0
  let mut at = start.ch
  let mut pass = 0
  while true {
    let found = if at <= 0 {
      -1
    } else {
      @js.str_last_index_of(lt, start_token, at - 1)
    }
    if found == -1 {
      if pass == 1 {
        return None
      }
      pass = 1
      at = lt.length()
      continue
    }
    if pass == 1 && found < start.ch {
      return None
    }
    if comment_any_re.matches(type_at(found + 1)) &&
      (
        found == 0 ||
        @js.str_slice(lt, found - end_token.length(), found) == end_token ||
        !comment_any_re.matches(type_at(found))
      ) {
      start_ch = found + start_token.length()
      break
    }
    at = found - 1
  }
  let mut depth = 1
  let mut end : Int32? = None
  let mut end_ch = 0
  for i = line; i <= cm.last_line() && end is None; i = i + 1 {
    let text = line_text(cm, i)
    let mut pos = if i == line { start_ch } else { 0 }
    while true {
      let mut next_open = @js.str_index_of(text, start_token, pos)
      let mut next_close = @js.str_index_of(text, end_token, pos)
      if next_open < 0 {
        next_open = text.length()
      }
      if next_close < 0 {
        next_close = text.length()
      }
      pos = if next_open < next_close { next_open } else { next_close }
      if pos == text.length() {
        break
      }
      if pos == next_open {
        depth += 1
      } else {
        depth -= 1
        if depth == 0 {
          end = Some(i)
          end_ch = pos
          break
        }
      }
      pos += 1
    }
  }
  match end {
    None => None
    Some(e) if line == e && end_ch == start_ch => None
    Some(e) =>
      Some({ from: Pos::new(line, start_ch), to: Pos::new(e, end_ch), })
  }
}

///|
fn init {
  @jsapi.register_installer(cmjs => {
    ignore(
      cmjs
      .get("registerGlobalHelper")
      .apply(
        @jsapi.js_array_of([
          JsVal::from_string("fold"),
          JsVal::from_string("comment"),
          @jsapi.js_function(args => {
            let mode = args.index(0)
            JsVal::from_bool(
              mode.get("blockCommentStart").truthy() &&
              mode.get("blockCommentEnd").truthy(),
            )
          }),
          finder_to_js(comment_finder),
        ]),
      ),
    )
  })
}
