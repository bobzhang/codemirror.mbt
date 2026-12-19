// CodeMirror 5's smart indentation of the golden samples, frozen by
// editor/test/gen_indent_fixtures.mjs into indent_cm5_data_test.mbt. Native
// indentation is measured against these answers: recording them needs the
// old modes, reading them does not.
//
// Each row is one line of the sample, written `empty/actual`: what the mode
// answered, with the state before the line, for an empty line (Enter at the
// end of the previous line) and for the line's own text (re-indenting it). An
// answer is a column, `P` for `CodeMirror.Pass`, `N` for any other value that
// is not a number, or `-` when the mode was not asked: for the text of a blank
// line, and for every line of a mode with no indentation.

///|
/// Where a language's answers come from.
#derive(Debug, Eq)
enum Cm5Source {
  /// Upstream CodeMirror 5, pinned in .repos/codemirror5.
  Upstream
  /// This project's own mode, for a language upstream lacks.
  Port
}

///|
/// The recorded answers for one golden sample.
struct Cm5Indentation {
  /// The golden language name (`@corpus.all_cases`).
  language : String
  /// `fingerprint` of the sample when it was recorded.
  fingerprint : UInt32
  /// The CodeMirror 5 mode spec: a MIME type or a JSON object.
  spec : String
  /// The name of the mode the spec resolved to.
  mode : String
  source : Cm5Source
  /// Whether the mode can indent at all.
  has_indent : Bool
  /// One `empty/actual` row per line.
  rows : Array[String]
}

///|
/// One answer of a row.
#derive(Debug, Eq)
enum Cm5Answer {
  Column(Int32)
  Pass
  Other
  NotAsked
}

///|
fn Cm5Answer::parse(text : StringView) -> Cm5Answer raise {
  match text {
    "P" => Pass
    "N" => Other
    "-" => NotAsked
    _ => Column(@string.parse_int(text))
  }
}

///|
/// The two answers of `row`: for an empty line, and for the line's own text.
fn cm5_answers(row : String) -> (Cm5Answer, Cm5Answer) raise {
  guard row.split("/").to_array() is [empty, actual] else {
    fail("bad row \{row}")
  }
  (Cm5Answer::parse(empty), Cm5Answer::parse(actual))
}

///|
/// FNV-1a over the UTF-16 code units of `text`, as the generator computes it.
fn fingerprint(text : String) -> UInt32 {
  let mut h : UInt32 = 0x811c9dc5
  for i in 0..<text.length() {
    h = (h ^ text.code_unit_at(i).to_int().reinterpret_as_uint()) * 0x01000193
  }
  h
}

///|
/// Whether `line` is only whitespace, as the generator's `/^\s*/` reads it
/// (ECMAScript white space and line terminators).
fn is_blank(line : StringView) -> Bool {
  for i in 0..<line.length() {
    match line.code_unit_at(i).to_int() {
      0x09 | 0x0A | 0x0B | 0x0C | 0x0D | 0x20 | 0xA0 | 0x1680 => ()
      0x2000..<=0x200A | 0x2028 | 0x2029 | 0x202F | 0x205F | 0x3000 | 0xFEFF =>
        ()
      _ => return false
    }
  }
  true
}

///|
test "CodeMirror 5 indentation is recorded for every golden sample, in order" {
  assert_eq(cm5_indentation.length(), @corpus.all_cases.length())
  for i, fixture in cm5_indentation {
    let (language, sample) = @corpus.all_cases[i]
    assert_eq(fixture.language, language)
    // A changed sample must be recorded again: rerun the generator.
    assert_eq(fixture.fingerprint, fingerprint(sample), msg=language)
    let lines = @syntax.lines(sample)
    assert_eq(fixture.rows.length(), lines.length())
    for j, row in fixture.rows {
      let (empty, actual) = cm5_answers(row)
      if fixture.has_indent {
        assert_true(empty != NotAsked, msg="\{language} line \{j + 1}")
        // The line's own text is asked about exactly when it has any.
        assert_eq(
          actual == NotAsked,
          is_blank(lines[j]),
          msg="\{language} line \{j + 1}",
        )
      } else {
        assert_eq((empty, actual), (NotAsked, NotAsked))
      }
    }
  }
}

///|
test "only MoonBit is recorded from this project's own mode" {
  let ported = cm5_indentation
    .filter(f => f.source == Port)
    .map(f => (f.language, f.spec, f.mode))
  assert_eq(ported, [("moonbit", "text/x-moonbit", "moonbit")])
}

///|
test "dialects resolve to the mode that defines them" {
  // A spec that names a dialect resolves to its family's mode, so a missing
  // dialect would show up as a different mode name here.
  let modes : Map[String, (String, String)] = {}
  for f in cm5_indentation {
    modes[f.language] = (f.spec, f.mode)
  }
  assert_eq(modes.get("php"), Some(("application/x-httpd-php", "php")))
  assert_eq(modes.get("postgres"), Some(("text/x-pgsql", "sql")))
  assert_eq(modes.get("tsx"), Some(("text/typescript-jsx", "jsx")))
  assert_eq(
    modes.get("python2"),
    Some(("{\"name\":\"python\",\"version\":2}", "python")),
  )
}
