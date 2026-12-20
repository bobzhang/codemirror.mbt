// CodeMirror 5's CSS indentation on samples harder than the golden ones,
// recorded from upstream's css.js (pinned in .repos/codemirror5) with an
// indent unit of 2 and a tab size of 4. Rows are `empty/actual`, as in
// golden/indent_cm5_data_test.mbt. Where native answers differently, the
// difference is listed with its reason; see the README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(dialect : Dialect, text : String) -> Array[String] {
  let tokenizer = mode(dialect~).tokenizer()
  guard tokenizer.indentation() is Some(indentation) else { abort("none") }
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let rows = []
  let answer = (indent : @syntax.Indent) => {
    match indent {
      Column(n) => n.to_string()
      Pass => "P"
      Default => "D"
      Keep => "K"
    }
  }
  for line in @syntax.lines(text) {
    let empty = answer(state.suggest(lexical, @syntax.Target::new(""), config))
    let target = @syntax.Target::new(line)
    let actual = if target.after.length() == 0 {
      "-"
    } else {
      answer(state.suggest(lexical, target, config))
    }
    rows.push("\{empty}/\{actual}")
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens(), tab_size=4)
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
  }
  rows
}

///|
/// Native rows against upstream's, with the intended differences: line
/// number, native row and reason.
fn check_against_cm5(
  dialect : Dialect,
  text : String,
  cm5 : Array[String],
  differences : Array[(Int32, String, String)],
) -> Unit raise {
  let native = rows(dialect, text)
  assert_eq(native.length(), cm5.length())
  let expected = cm5.copy()
  for difference in differences {
    let (line, row, _) = difference
    assert_true(expected[line - 1] != row, msg="line \{line} agrees")
    expected[line - 1] = row
  }
  for i, row in native {
    assert_eq(row, expected[i], msg="line \{i + 1}")
  }
}

///|
test "CSS indentation against CodeMirror 5" {
  let text =
    #|@media screen and
    #|    (max-width: 100px) {
    #|  a { color: red;
    #|      background:
    #|        url(x.png)
    #|        no-repeat; }
    #|}
    #|.a,
    #|.b {
    #|  margin: 0
    #|    auto;
    #|  font-family: "a{b",
    #|    serif;
    #|  }
    #|/* { not a block
    #|   } */
    #|@import "x.css" screen and (
    #|  color
    #|);
    #|a[href^="x"
    #|  ] {
    #|  color: rgba(
    #|    1, 2,
    #|    3, 4
    #|  );
    #|}
    #|	b {
    #|	color: blue;
    #|	}
    #|@font-face {
    #|  font-family: x;
    #|}
    #|@keyframes spin {
    #|  from { top: 0 }
    #|  to {
    #|    top: 10px;
    #|  }
    #|}
    #|@supports (display:
    #|  grid) {
    #|  div { display: grid }
    #|}
    #|x { y: z } q {
    #|  r: s;
    #|}
    #|  }
    #|)
    #|}
    #|
  check_against_cm5(
    Css,
    text,
    [
      "0/0", "2/2", "6/6", "4/4", "8/8", "8/8", "6/0", "0/0", "0/0", "2/2", "4/4",
      "2/2", "4/4", "2/0", "0/0", "0/0", "0/0", "2/2", "2/0", "0/0", "0/0", "4/4",
      "4/4", "4/4", "4/2", "4/0", "0/0", "6/6", "6/0", "0/0", "2/2", "2/0", "0/0",
      "2/2", "2/2", "4/4", "4/2", "2/0", "0/0", "2/2", "4/4", "4/0", "0/0", "2/2",
      "2/0", "0/0", "0/0", "0/0", "0/-",
    ],
    [],
  )
}

///|
test "SCSS indentation against CodeMirror 5" {
  let text =
    #|$map: (
    #|  key: value,
    #|  other: 2
    #|);
    #|.a {
    #|  &:hover {
    #|    color: red;
    #|  }
    #|  .b & {
    #|    margin: 0;
    #|  }
    #|  font: {
    #|    family: x;
    #|    size: 2px;
    #|  }
    #|  @include mix(
    #|    1px,
    #|    2px
    #|  );
    #|  width: calc(
    #|    100% - #{$x}
    #|  );
    #|  @media (min-width: 1px) {
    #|    top: 0;
    #|  }
    #|  #{$prop}-left: 1px;
    #|  @if $a == 1 {
    #|    b: c;
    #|  } @else {
    #|    d: e;
    #|  }
    #|  // comment {
    #|  unknownprop: 1px
    #|    2px;
    #|}
    #|@mixin foo($a,
    #|           $b) {
    #|  x: $a;
    #|}
    #|%ph {
    #|  y: z;
    #|}
    #|
  check_against_cm5(
    Scss,
    text,
    [
      "0/0", "2/2", "2/2", "2/0", "0/0", "2/2", "4/4", "4/2", "2/2", "4/4", "4/2",
      "2/2", "4/4", "4/4", "4/2", "2/2", "4/4", "4/4", "4/4", "2/2", "4/4", "4/2",
      "2/2", "4/4", "4/2", "2/2", "0/0", "4/4", "4/0", "4/4", "4/0", "0/0", "0/0",
      "0/0", "0/0", "0/0", "2/2", "13/13", "13/0", "0/0", "2/2", "2/0", "0/-",
    ],
    [
      (
        19, "4/2", "upstream pushes no parentheses inside `@include`, so `)` does not dedent",
      ),
      (
        27, "2/2", "upstream loses the block after `#{$prop}-left: 1px;` (line 26), and every later answer with it",
      ),
      (29, "4/2", "the same lost block"),
      (31, "4/2", "the same lost block"),
      (32, "2/2", "the same lost block"),
      (33, "2/2", "the same lost block"),
      (
        34, "4/4", "the same lost block; without it, upstream gives 2, as a value continues only after a property it knows",
      ),
      (35, "2/0", "the same lost block"),
    ],
  )
}

///|
test "Less indentation against CodeMirror 5" {
  let text =
    #|@var: 1px;
    #|.mixin(@a; @b: 2) {
    #|  width: @a;
    #|}
    #|.guard when (@mode = huge) {
    #|  width: 100%;
    #|}
    #|.a {
    #|  .mixin(1px;
    #|    2px);
    #|  @media (min-width: 768px) {
    #|    float: left;
    #|  }
    #|  &-b {
    #|    c: d;
    #|  }
    #|  @r: {
    #|    e: f;
    #|  };
    #|  .g();
    #|}
    #|@detached: {
    #|  background: red;
    #|};
    #|.@{name}-x {
    #|  h: i;
    #|}
    #|@plugin "x";
    #|
  check_against_cm5(
    Less,
    text,
    [
      "0/0", "0/0", "2/2", "2/0", "0/0", "2/2", "2/0", "0/0", "2/2", "4/4", "2/2",
      "4/4", "4/2", "2/2", "4/4", "4/2", "2/2", "4/4", "4/4", "2/2", "2/0", "0/0",
      "2/2", "2/2", "0/0", "2/2", "2/0", "0/0", "0/-",
    ],
    [
      (19, "4/2", "upstream does not dedent the `}` of a detached ruleset"),
      (24, "2/0", "upstream does not dedent the `}` of a detached ruleset"),
    ],
  )
}
