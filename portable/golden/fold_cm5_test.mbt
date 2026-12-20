// CodeMirror 5's code folding of the golden samples, frozen by
// test/gen_fold_fixtures.mjs into fold_cm5_data_test.mbt.
//
// `finders` are the finders recorded: those the port has that upstream's
// getHelpers finds somewhere in the sample. `folds` lists the ranges they
// found, asked at each line's start, middle and end: `finder line from-to`
// when a finder found the same range at all three, else `finder line:ch
// from-to` for each position where it found one. Upstream's `auto` tries
// the helpers of the mode at the position in turn, so its answers follow
// from these (MoonBit, recorded from the port, lists `auto` itself).
//
// The rest is what the finders read of the editor, so that the portable
// finders (`@cm5`) can be replayed on exactly what upstream's read, whatever
// tokenizer this project has: `styles` (getTokenTypeAt, `line:ch style`, no
// style for an unstyled token), `tokens` (getTokenAt, `line:ch start end
// style`) and the modes getModeAt answered: `mode_at` lists (`line:ch
// index`) every answer at a position other than each line's start, middle
// and end, and those at them that are not `modes[common_mode]`.

///|
/// What getModeAt answered: the facts `@cm5.ModeInfo` has, and the fold
/// helpers upstream's getHelpers found for the mode.
struct Cm5Mode {
  name : String
  helper_type : String?
  fold : Array[String]?
  block_comment : (String, String)?
  helpers : Array[String]
}

///|
/// The recorded folds of one golden sample.
struct Cm5Folds {
  /// The golden language name (`@corpus.all_cases`).
  language : String
  /// `fingerprint` of the sample when it was recorded.
  fingerprint : UInt32
  /// The CodeMirror 5 mode spec: a MIME type or a JSON object.
  spec : String
  /// The name of the mode the spec resolved to.
  mode : String
  source : Cm5Source
  finders : Array[String]
  folds : Array[String]
  modes : Array[Cm5Mode]
  common_mode : Int32
  mode_at : Array[String]
  styles : Array[String]
  tokens : Array[String]
}

///|
/// A sample as upstream's finders read it: its lines, and the recorded
/// answers. Asking anything upstream was not asked is an error.
struct Replay {
  language : String
  lines : Array[String]
  styles : Map[String, String?]
  tokens : Map[String, @cm5.Token]
  modes : Array[Cm5Mode]
  common_mode : Int32
  mode_at : Map[String, Int32]
  /// What the port asked that upstream did not.
  unasked : Array[String]
}

///|
fn key(pos : @fold.Pos) -> String {
  "\{pos.line}:\{pos.ch}"
}

///|
/// A position written `line:ch`.
fn parse_pos(at : String) -> @fold.Pos raise {
  guard at.split(":").to_array() is [line, ch] else {
    fail("bad position \{at}")
  }
  @fold.Pos::new(@string.parse_int(line), @string.parse_int(ch))
}

///|
/// `text` split at its first space, or all of it and "".
fn split_first(text : String) -> (String, String) {
  match text.find(" ") {
    Some(i) =>
      (
        text.unsafe_view(start=0, end=i).to_owned(),
        text.unsafe_view(start=i + 1, end=text.length()).to_owned(),
      )
    None => (text, "")
  }
}

///|
fn Replay::new(fixture : Cm5Folds, sample : String) -> Replay raise {
  let lines = @syntax.lines(sample).map(l => l.to_owned())
  let styles = Map([])
  for row in fixture.styles {
    let (at, style) = split_first(row)
    styles[at] = if style == "" { None } else { Some(style) }
  }
  let tokens = Map([])
  for row in fixture.tokens {
    let (at, rest) = split_first(row)
    let (start, rest) = split_first(rest)
    let (end, style) = split_first(rest)
    let start = @string.parse_int(start)
    let end = @string.parse_int(end)
    let line = lines[parse_pos(at).line]
    tokens[at] = (
      {
        start,
        end,
        string: line.unsafe_view(start~, end~).to_owned(),
        style: if style == "" {
          None
        } else {
          Some(style)
        },
      } : @cm5.Token)
  }
  let mode_at = Map([])
  for row in fixture.mode_at {
    let (at, index) = split_first(row)
    mode_at[at] = @string.parse_int(index)
  }
  {
    language: fixture.language,
    lines,
    styles,
    tokens,
    modes: fixture.modes,
    common_mode: fixture.common_mode,
    mode_at,
    unasked: [],
  }
}

///|
fn Replay::mode_at(self : Replay, pos : @fold.Pos) -> Cm5Mode {
  match self.mode_at.get(key(pos)) {
    Some(index) => self.modes[index]
    None => {
      let sampled = self.lines.get(pos.line) is Some(text) &&
        columns(text).contains(pos.ch)
      if !sampled {
        self.unasked.push("getModeAt \{key(pos)}")
      }
      self.modes[self.common_mode]
    }
  }
}

///|
impl @cm5.Source for Replay with fn first_line(_) {
  0
}

///|
impl @cm5.Source for Replay with fn last_line(self) {
  self.lines.length() - 1
}

///|
impl @cm5.Source for Replay with fn line(self, n) {
  self.lines.get(n)
}

///|
impl @cm5.Source for Replay with fn tab_size(_) {
  4
}

///|
impl @cm5.Source for Replay with fn token_style(self, pos) {
  match self.styles.get(key(pos)) {
    Some(style) => style
    None => {
      self.unasked.push("getTokenTypeAt \{key(pos)}")
      None
    }
  }
}

///|
impl @cm5.Source for Replay with fn token(self, pos) {
  match self.tokens.get(key(pos)) {
    Some(token) => token
    None => {
      self.unasked.push("getTokenAt \{key(pos)}")
      { start: pos.ch, end: pos.ch, string: "", style: None, }
    }
  }
}

///|
impl @cm5.Source for Replay with fn mode(self, pos) {
  let mode = self.mode_at(pos)
  {
    name: mode.name,
    helper_type: mode.helper_type,
    fold: mode.fold,
    block_comment: mode.block_comment,
  }
}

///|
/// Whether upstream's `auto` at `pos` only uses helpers the port has (the
/// XML finder, for one, stays in the browser's fold addon).
fn Replay::auto_is_portable(self : Replay, pos : @fold.Pos) -> Bool {
  self.mode_at(pos).helpers.iter().all(h => @cm5.finder_named(h) is Some(_))
}

///|
test "CodeMirror 5 folds are recorded for every golden sample, in order" {
  assert_eq(cm5_folds.length(), @corpus.all_cases.length())
  for i, fixture in cm5_folds {
    let (language, sample) = @corpus.all_cases[i]
    assert_eq(fixture.language, language)
    // A changed sample must be recorded again: rerun the generator.
    assert_eq(fixture.fingerprint, fingerprint(sample), msg=language)
  }
  let ported = cm5_folds
    .filter(f => f.source == Port)
    .map(f => (f.language, f.spec, f.mode))
  assert_eq(ported, [("moonbit", "text/x-moonbit", "moonbit")])
}

///|
/// The positions the finders are asked at on a line: its start, middle and
/// end.
fn columns(text : String) -> Array[Int32] {
  let out = [0]
  for ch in [text.length() / 2, text.length()] {
    if !out.contains(ch) {
      out.push(ch)
    }
  }
  out
}

///|
/// The rows `finder` gives on line `line`, as the generator writes them.
fn finder_rows(
  source : &@cm5.Source,
  name : String,
  finder : @cm5.Finder,
  line : Int32,
  text : String,
) -> Array[String] {
  let cols = columns(text)
  let found = cols.map(ch => {
    finder(source, @fold.Pos::new(line, ch)).map(r => {
      "\{key(r.from)}-\{key(r.to)}"
    })
  })
  if found.iter().all(r => r is Some(_) && r == found[0]) {
    return ["\{name} \{line} \{found[0].unwrap()}"]
  }
  let out = []
  for i, r in found {
    if r is Some(r) {
      out.push("\{name} \{line}:\{cols[i]} \{r}")
    }
  }
  out
}

///|
/// The recorded range of `finder` at `pos`, if any.
fn recorded(fixture : Cm5Folds, finder : String, pos : @fold.Pos) -> String? {
  for row in fixture.folds {
    guard row.split(" ").map(s => s.to_owned()).collect() is [name, at, range] &&
      name == finder else {
      continue
    }
    if at == "\{pos.line}" || at == key(pos) {
      return Some(range)
    }
  }
  None
}

///|
test "the portable finders fold as CodeMirror 5, on what it read" {
  let mismatches = []
  let mut autos = 0
  let mut skipped = 0
  for i, fixture in cm5_folds {
    guard fixture.source is Upstream else { continue }
    let replay = Replay::new(fixture, @corpus.all_cases[i].1)
    let found = []
    for line, text in replay.lines {
      for name in fixture.finders {
        guard @cm5.finder_named(name) is Some(finder) else {
          fail("\{fixture.language}: no finder \{name}")
        }
        found.append(finder_rows(replay, name, finder, line, text))
      }
      for ch in columns(text) {
        let pos = @fold.Pos::new(line, ch)
        // `auto`, where all of upstream's helpers are portable (XML's stays
        // in the browser's fold addon): the first helper's range.
        guard replay.auto_is_portable(pos) else {
          skipped += 1
          continue
        }
        autos += 1
        let helpers = replay.mode_at(pos).helpers
        let got = @cm5.mode_helpers(replay, pos)
        if got != helpers {
          mismatches.push(
            "\{fixture.language} helpers at \{key(pos)}: \{got} != \{helpers}",
          )
        }
        let want = helpers
          .iter()
          .filter_map(h => recorded(fixture, h, pos))
          .head()
        let got = @cm5.auto_finder(replay, pos).map(r => {
          "\{key(r.from)}-\{key(r.to)}"
        })
        if got != want {
          mismatches.push(
            "\{fixture.language} auto at \{key(pos)}: \{got} != \{want}",
          )
        }
      }
    }
    if found != fixture.folds {
      mismatches.push("\{fixture.language}: \{found} != \{fixture.folds}")
    }
    for q in replay.unasked {
      mismatches.push("\{fixture.language} asked: \{q}")
    }
  }
  assert_eq(mismatches, [])
  inspect(
    "\{autos} positions where auto was compared, \{skipped} with the XML helper",
    content=(
      #|9032 positions where auto was compared, 680 with the XML helper
    ),
  )
}
