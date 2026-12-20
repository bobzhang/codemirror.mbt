// CodeMirror 5's CSS indentation on samples harder than the golden ones,
// recorded from upstream's css.js (pinned in .repos/codemirror5) with an
// indent unit of 2 and a tab size of 4, against the rules (rules.mbt).
// Rows are `empty/actual`, as in golden/indent_cm5_data_test.mbt. Where the
// rules answer differently, the difference is listed with its reason; see
// the README. The samples are indented oddly on purpose: rules build on
// the lines above as written, where upstream counts contexts.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(dialect : Dialect, text : String) -> Array[String] {
  let tokenizer = mode(dialect~).tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let done : Array[@syntax.Above] = []
  let mut lexical = tokenizer.initial
  let rows = []
  let answer = (target : StringView) => {
    let mut k = done.length()
    let above = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(done[k])
    })
    match tokenizer.indent(target, lexical, above, config) {
      Some(Column(n)) => n.to_string()
      Some(Pass) => "P"
      Some(Default) => "D"
      Some(Keep) => "K"
      None => abort("no rules")
    }
  }
  for line in @syntax.lines(text) {
    let empty = answer("")
    let target = @syntax.Target::new(line)
    let actual = if target.after.length() == 0 {
      "-"
    } else {
      answer(target.after)
    }
    rows.push("\{empty}/\{actual}")
    done.push({ text: line, from: 0, before: lexical, })
    lexical = tokenizer.tokenize_line(line, lexical, sink)
    sink.clear()
  }
  rows
}

///|
/// The rules' rows against upstream's, with the intended differences: line
/// number, the rules' row and reason.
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
  let lines = @syntax.lines(text)
  let wrong = StringBuilder()
  for i, row in native {
    if row != expected[i] {
      wrong.write_string(
        "\{i + 1}: expected \{expected[i]}, rules \{row} | \{lines[i]}\n",
      )
    }
  }
  if wrong.to_string() != "" {
    fail(wrong.to_string())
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
    [
      (
        3, "2/2", "a block opened after a prelude continued over lines goes one unit in from where the at-rule started",
      ),
      (7, "2/0", "the same block"),
      (16, "P/P", "a block comment's lines are left as they are"),
      (21, "2/0", "rules count an attribute selector's `[`"),
      (
        22, "2/2", "the block opened by `] {` builds on where its selector started, `a[href^=\"x\"` at 0",
      ),
      (26, "2/0", "the same"),
      (29, "4/4", "rules go back to `b {` as written, at 4"),
      (30, "4/4", "the same `b {` at 4"),
      (
        41, "2/2", "rules build on where `@supports (display:` started, as Prettier does",
      ),
      (42, "2/0", "the same"),
      (47, "2/0", "rules keep a stray `}` where it is"),
    ],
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
      (
        38, "2/2", "rules build on where `@mixin foo($a,` started, not on `$b) {`'s column",
      ),
      (39, "2/0", "the same"),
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
