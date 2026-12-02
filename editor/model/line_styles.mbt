// A line's highlighting data, computed by the editor's highlighter.

///|
/// The highlighting info for a line: a mode generation followed by
/// (end, style) pairs.
pub(all) struct LineStyles {
  mode_gen : Int32
  ends : Array[Int32]
  styles : Array[String?]
}

///|
pub(all) struct StyleClasses {
  mut bg_class : String?
  mut text_class : String?
}

///|
/// A saved highlighting state, with the number of lines the mode looked
/// ahead when producing it.
pub(all) struct SavedContext {
  state : &@mode.ModeState
  look_ahead : Int32
}
