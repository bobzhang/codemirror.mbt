// Names from the document model and positions that the commands use
// unqualified. A private `using`, so the interface still names `@model`.

///|
using @model {
  type Doc,
  type Line,
  clip_pos,
  get_line,
  get_order,
  line_end_pos,
  line_no_,
  replace_range_inner,
  skip_atomic_or_start,
  visual_line,
  visual_line_end,
}

///|
using @selection {type Pos, type Range, type Sticky, cmp, equal_cursor_pos}
