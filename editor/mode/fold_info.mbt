///|
/// What code folding reads of the mode (`@cm5.Source::mode`): its name,
/// helper type, the fold helpers its `fold` property names, and its block
/// comment delimiters.
pub fn Mode::fold_info(self : Mode) -> @cm5.ModeInfo {
  {
    name: self.name,
    helper_type: self.helper_type,
    fold: match self.props.get("fold") {
      Some(String(name)) => Some([name])
      Some(Array(names)) =>
        Some(
          names.filter_map(n => {
            match n {
              String(name) => Some(name)
              _ => None
            }
          }),
        )
      _ => None
    },
    block_comment: match (self.block_comment_start, self.block_comment_end) {
      (Some(s), Some(e)) => Some((s, e))
      _ => None
    },
  }
}
