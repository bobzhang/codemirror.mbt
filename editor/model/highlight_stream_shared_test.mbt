// A mode whose state keeps the last stream it tokenized, as the overlay mode
// does. The test reads the stream through `captured` after a token query.

///|
priv struct Keeper {
  mut stream : @mode.StringStream?
  captured : Ref[@mode.StringStream?]
  oracle_while_tokenizing : Ref[Bool]
}

///|
impl @mode.ModeState for Keeper with fn copy(self) {
  {
    stream: None,
    captured: self.captured,
    oracle_while_tokenizing: self.oracle_while_tokenizing,
  }
}

///|
impl @mode.ModeState for Keeper with fn token(self, stream) {
  self.stream = Some(stream)
  self.captured.val = Some(stream)
  if stream.line_oracle is Some(_) {
    self.oracle_while_tokenizing.val = true
  }
  stream.skip_to_end()
  None
}

///|
/// Query a token with the keeping mode: whether the stream had its oracle
/// while tokenizing, and the stream the state kept.
fn kept_stream_after_query() -> (Bool, @mode.StringStream) {
  let captured : Ref[@mode.StringStream?] = { val: None, }
  let during : Ref[Bool] = { val: false, }
  let doc = @model.Doc::new("abc\ndef")
  doc.set_mode(
    @mode.Mode::new("keeper", _ => {
      stream: None,
      captured,
      oracle_while_tokenizing: during,
    }),
  )
  let cfg : @model.HighlightConfig = {
    tab_size: 4,
    flatten_spans: true,
    add_mode_class: false,
    max_highlight_length: 10000,
    mode_gen: 1,
    overlays: [],
    view_from: 0,
    view_to: 10,
  }
  ignore(@model.take_token(doc, cfg, @selection.Pos::new(0, 3), false))
  (during.val, captured.val.unwrap())
}
