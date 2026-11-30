///|
pub using @selection {
  type Pos,
  type Range,
  type Selection,
  type Sticky,
  cmp,
  copy_pos,
  equal_cursor_pos,
  min_pos,
  max_pos,
  simple_selection,
}

///|
fn selections_may_touch(cm : Editor?) -> Bool {
  cm is Some(editor) && editor.options.selections_may_touch
}

///|
pub fn normalize_selection(
  cm : Editor?,
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  @selection.normalize_ranges_in_place(
    ranges,
    primary_index=prim_index,
    allow_touching=selections_may_touch(cm),
  )
}
