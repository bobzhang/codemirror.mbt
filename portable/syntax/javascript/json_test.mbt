///|
fn strict(text : String) -> String {
  @syntax.render(text, @javascript.json().tokenizer().tokenize(text))
}

// The first cases are openseek's strict JSON lexer tests
// (editor/syntax/lang_json/lexer_test.mbt), with the same sources. Under
// the tag mapping in the README the results agree, except that a key is a
// property, an escape is its own token, and characters JSON does not allow
// are invalid rather than punctuation.

///|
test "openseek: object with string values and literals" {
  inspect(
    strict(
      (
        #|{
        #|  "name": "fixture",
        #|  "size": -12.5e2,
        #|  "ok": true,
        #|  "tags": ["a", "b"],
        #|  "next": null
        #|}
      ),
    ),
    content=(
      #|1|[punctuation {]
      #|2|  [property "name"][punctuation :] [string "fixture"][punctuation ,]
      #|3|  [property "size"][punctuation :] [number -12.5e2][punctuation ,]
      #|4|  [property "ok"][punctuation :] [variable+builtin+readonly true][punctuation ,]
      #|5|  [property "tags"][punctuation :] [punctuation [][string "a"][punctuation ,] [string "b"][punctuation ],]
      #|6|  [property "next"][punctuation :] [variable+builtin+readonly null]
      #|7|[punctuation }]
      #|
    ),
  )
}

///|
test "openseek: strict JSON does not recognize comments" {
  inspect(
    strict(
      (
        #|// heading
        #|{ /* multi
        #|line */ "key": 1 }
      ),
    ),
    content=(
      #|1|[invalid //] [invalid heading]
      #|2|[punctuation {] [invalid /*] [invalid multi]
      #|3|[invalid line] [invalid */] [property "key"][punctuation :] [number 1] [punctuation }]
      #|
    ),
  )
}

///|
test "openseek: strict JSON carries nothing from line to line" {
  // Past the first line, which alone may start with a byte order mark,
  // every line ends in the same state.
  let tokenizer = @javascript.json().tokenizer()
  let sink = @syntax.TokenSink::new(Abort)
  let second = tokenizer.tokenize_line("[", tokenizer.initial, sink)
  sink.clear()
  let after = tokenizer.tokenize_line("/* not a comment", second, sink)
  assert_true(after == second)
  sink.clear()
  let after = tokenizer.tokenize_line("\"unterminated", second, sink)
  assert_true(after == second)
}

///|
test "openseek: bare words are invalid outside strings" {
  inspect(
    strict("{ bad: 1 }"),
    content=(
      #|1|[punctuation {] [invalid bad][punctuation :] [number 1] [punctuation }]
      #|
    ),
  )
}

///|
test "openseek: literals and prefixed bare words" {
  inspect(
    strict("[true, false, null, trueish, nullx]"),
    content=(
      #|1|[punctuation [][variable+builtin+readonly true][punctuation ,] [variable+builtin+readonly false][punctuation ,] [variable+builtin+readonly null][punctuation ,] [invalid trueish][punctuation ,] [invalid nullx][punctuation ]]
      #|
    ),
  )
}

///|
test "openseek: fallback characters keep UTF-16 offsets" {
  let text = "[🌟]"
  let tokens = @javascript.json().tokenizer().tokenize(text)[0]
  inspect(
    tokens.map(t => "\{t.start}-\{t.end} \{t.tag}").join(" "),
    content=(
      #|0-1 punctuation 1-3 invalid 3-4 punctuation
    ),
  )
}

///|
test "numbers" {
  inspect(
    strict(
      "[0, -0, 1.5, -12.5e2, 1E+3, 2e-7, 01, 1., .5, -, 1e, 0x1, 1_000, 3n, +1]",
    ),
    content=(
      #|1|[punctuation [][number 0][punctuation ,] [number -0][punctuation ,] [number 1.5][punctuation ,] [number -12.5e2][punctuation ,] [number 1E+3][punctuation ,] [number 2e-7][punctuation ,] [invalid 01][punctuation ,] [invalid 1.][punctuation ,] [invalid .5][punctuation ,] [invalid -][punctuation ,] [invalid 1e][punctuation ,] [invalid 0x1][punctuation ,] [invalid 1_000][punctuation ,] [invalid 3n][punctuation ,] [invalid +1][punctuation ]]
      #|
    ),
  )
}

///|
test "strings and escapes" {
  inspect(
    strict(
      (
        #|{"a\"b": "\\ \/ \b \f \n \r \t \u00e9 \uD83C\uDF1F", "bad": "\x \u12 \q"}
      ),
    ),
    content=(
      #|1|[punctuation {][property "a][escape \"][property b"][punctuation :] [string "][escape \\][string  ][escape \/][string  ][escape \b][string  ][escape \f][string  ][escape \n][string  ][escape \r][string  ][escape \t][string  ][escape \u00e9][string  ][escape \uD83C\uDF1F][string "][punctuation ,] [property "bad"][punctuation :] [string "][invalid \x][string  ][invalid \u][string 12 ][invalid \q][string "][punctuation }]
      #|
    ),
  )
}

///|
test "only JSON's whitespace separates" {
  // A byte order mark at the start of a line, then one inside an array,
  // and a no-break space before a colon.
  let text = "\u{FEFF}[0,\u{FEFF}1, {\"key\"\u{A0}:1}]"
  let tokens = @javascript.json().tokenizer().tokenize(text)[0]
  inspect(
    tokens.map(t => "\{t.start}-\{t.end} \{t.tag}").join(" "),
    content=(
      #|1-2 punctuation 2-3 number 3-4 punctuation 4-5 invalid 5-6 number 6-7 punctuation 8-9 punctuation 9-14 string 14-15 invalid 15-16 punctuation 16-17 number 17-19 punctuation
    ),
  )
}

///|
test "a byte order mark is invalid past the first line" {
  let text = "\u{FEFF}[\n\u{FEFF}1]"
  let lines = @javascript.json().tokenizer().tokenize(text)
  inspect(
    lines
    .map(tokens => tokens.map(t => "\{t.start}-\{t.end} \{t.tag}").join(" "))
    .join(" | "),
    content=(
      #|1-2 punctuation | 0-1 invalid 1-2 number 2-3 punctuation
    ),
  )
}

///|
test "a key needs its colon on the same line" {
  inspect(
    strict(
      (
        #|{"key"
        #|: "value", "k" : 1}
      ),
    ),
    content=(
      #|1|[punctuation {][string "key"]
      #|2|[punctuation :] [string "value"][punctuation ,] [property "k"] [punctuation :] [number 1][punctuation }]
      #|
    ),
  )
}

///|
test "an unterminated string ends with its line" {
  inspect(
    strict(
      (
        #|{"a": "open
        #|"b": 2}
      ),
    ),
    content=(
      #|1|[punctuation {][property "a"][punctuation :] [string "open]
      #|2|[property "b"][punctuation :] [number 2][punctuation }]
      #|
    ),
  )
}

///|
test "JSON Lines: each record stands alone" {
  inspect(
    strict(
      (
        #|{"id": 1, "note": "/* not a comment"}
        #|/* stray
        #|{"id": 2}
      ),
    ),
    content=(
      #|1|[punctuation {][property "id"][punctuation :] [number 1][punctuation ,] [property "note"][punctuation :] [string "/* not a comment"][punctuation }]
      #|2|[invalid /*] [invalid stray]
      #|3|[punctuation {][property "id"][punctuation :] [number 2][punctuation }]
      #|
    ),
  )
}

///|
test "raw control characters and a bad escape before a surrogate pair" {
  let text = "[\"a\tb\", \"\\🌟\"]"
  let tokens = @javascript.json().tokenizer().tokenize(text)[0]
  inspect(
    tokens.map(t => "\{t.start}-\{t.end} \{t.tag}").join(" "),
    content=(
      #|0-1 punctuation 1-3 string 3-4 invalid 4-6 string 6-7 punctuation 8-9 string 9-12 invalid 12-13 string 13-14 punctuation
    ),
  )
}

///|
test "jsonc and json5 keep JavaScript's reading" {
  let registry = @syntax.Registry::new(@javascript.languages())
  let text = "{\"a\": 1 /* note */} // done"
  for name in ["jsonc", "json5"] {
    let tokens = registry.tokenizer(name).unwrap().tokenize(text)
    assert_eq(
      @syntax.render(text, tokens),
      @syntax.render(
        text,
        @javascript.mode(dialect=Json).tokenizer().tokenize(text),
      ),
    )
  }
  inspect(
    @syntax.render(text, registry.tokenizer("json").unwrap().tokenize(text)),
    content=(
      #|1|[punctuation {][property "a"][punctuation :] [number 1] [invalid /*] [invalid note] [invalid */][punctuation }] [invalid //] [invalid done]
      #|
    ),
  )
}
