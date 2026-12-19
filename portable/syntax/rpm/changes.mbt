///|
/// openSUSE `.changes` files, the change logs kept beside spec files, as a
/// `Mode[Unit]`. An entry is a line of dashes, a header line with the date
/// and the packager's e-mail address, then `-` items. Every line stands on
/// its own, so there is no state.
pub fn changes_mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("rpm-changes", initial=(), tokenize_line=changes_line)
}

///|
/// The `.changes` mode with its state erased.
pub let changes_tokenizer : @syntax.Tokenizer = changes_mode().tokenizer()

///|
fn changes_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  lexmatch line {
    // The separator between entries.
    re"^---+[ \t]*$" as s => sink.push(0, s.length(), punctuation)
    // `Mon Jan  2 12:34:56 UTC 2017 - packager@example.com`
    (
      re"^(?:Mon|Tue|Wed|Thu|Fri|Sat|Sun) (?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)  ?[0-9][0-9]? [0-9][0-9]:[0-9][0-9](?::[0-9][0-9])? [A-Z][A-Z][A-Z][A-Z]? [0-9][0-9][0-9][0-9]" as date,
      after=rest,
    ) => {
      sink.push(0, date.length(), heading)
      lexmatch rest {
        (re"^[ \t]+-[ \t]*" as dash, after=_) => {
          let at = date.length() + spaces_end(rest, 0)
          sink.push(at, at + 1, punctuation)
          references(line, date.length() + dash.length(), None, sink)
        }
        _ => references(line, date.length(), None, sink)
      }
    }
    // An item, or an item nested in one: `- text`, `  * text`.
    (re"^[ \t]*[\-*+][ \t]", after=rest) => {
      let marker = line.length() - rest.length() - 2
      sink.push(marker, marker + 1, punctuation)
      references(line, marker + 1, None, sink)
    }
    _ => references(line, 0, None, sink)
  }
}
