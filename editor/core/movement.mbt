// The browser editor's motion methods, over the portable motion in
// @commands.

///|
pub fn Editor::find_pos_h(
  self : Editor,
  from : Pos,
  amount : Int32,
  unit : String,
  visually~ : Bool = false,
) -> Pos {
  @commands.find_pos_h_by(self, from, amount, unit, visually)
}

///|
pub fn Editor::move_h(self : Editor, dir : Int32, unit : String) -> Unit {
  @commands.move_h(self, dir, unit)
}

///|
pub fn Editor::delete_h(self : Editor, dir : Int32, unit : String) -> Unit {
  @commands.delete_h(self, dir, unit)
}

///|
pub fn Editor::find_pos_v(
  self : Editor,
  from : Pos,
  amount : Int32,
  unit : String,
  goal_column? : Double,
) -> Pos {
  @commands.find_pos_v_by(self, from, amount, unit, goal_column)
}

///|
pub fn Editor::move_v(self : Editor, dir : Int32, unit : String) -> Unit {
  @commands.move_v(self, dir, unit)
}

///|
/// Find the word at the given position (as returned by coordsChar).
pub fn Editor::find_word_at(self : Editor, pos : Pos) -> Range {
  @commands.find_word_at(self, pos)
}
