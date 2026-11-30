///|
/// CodeMirror editor copies share the mode’s last token type.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw UTF-16 token with host layout measurements.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  indentation~ : () -> Int32,
  lowercase~ : (String) -> String,
) -> (Int32, String?) {
  let stream : Stream = {
    line,
    pos,
    start,
    width: _ => 1,
    // Embedded token starts can split a scalar. Keep callback strings valid, as
    // in raw_line_reader, while returning the original UTF-16 cursor positions.
    slice: (a, b) => @lexer.token_text(line[:], a, b),
    closing_delimiter: (needle, from) => {
      @tokenizer.closing_delimiter(line, needle, from)
    },
    find_literal: (needle, from) => {
      line
      .unsafe_view(start=from, end=line.length())
      .find(needle[:])
      .map(i => from + i)
    },
    lowercase,
    indentation,
  }
  let style = self.read(stream)
  (stream.pos, style)
}

///|
/// Read a CodeMirror state property for consumers of the mode.
pub fn State::get_property(self : State, key : String) -> Json {
  match key {
    "state" => Json::string(self.state)
    "context" => context_json(self.context)
    "stateArg" =>
      match self.state_arg {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
fn context_json(c : Context) -> Json {
  {
    "type": Json::string(c.ty),
    "indent": Json::number(c.indent.to_double()),
    "prev": match c.prev {
      Some(p) => context_json(p)
      None => Json::null()
    },
  }
}

///|
/// Iterate over the completion vocabulary used by the CSS MIME option.
pub fn mime_words(key : String) -> Iter[String] {
  match key {
    "documentTypes" => document_types_list.iter()
    "mediaTypes" => media_types_list.iter()
    "mediaFeatures" => media_features_list.iter()
    "mediaValueKeywords" => media_value_keywords_list.iter()
    "propertyKeywords" => property_keywords_list.iter()
    "nonStandardPropertyKeywords" => non_standard_property_keywords_list.iter()
    "fontProperties" => font_properties_list.iter()
    "counterDescriptors" => counter_descriptors_list.iter()
    "colorKeywords" => color_keywords_list.iter()
    "valueKeywords" => value_keywords_list.iter()
    _ => Iter::empty()
  }
}
