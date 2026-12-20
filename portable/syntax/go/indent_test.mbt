// CodeMirror 5's Go indentation on samples harder than the golden one,
// recorded from upstream's go.js (pinned in .repos/codemirror5) with an
// indent unit of 2 and a tab size of 4:
//
//   node editor/test/cm5_indent_rows.mjs text/x-go <sample> .repos/codemirror5/mode/go/go.js
//
// Rows are `empty/actual`, as in golden/indent_cm5_data_test.mbt. Where
// native answers differently, the difference is listed with its reason;
// see the README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(text : String) -> Array[String] {
  let tokenizer = @go.mode().tokenizer()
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
  text : String,
  cm5 : Array[String],
  differences : Array[(Int32, String, String)],
) -> Unit raise {
  let native = rows(text)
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
test "Go indentation against CodeMirror 5: brackets, alignment and the line a closer resets" {
  let text =
    #|package main
    #|
    #|import (
    #|	"fmt"
    #|	"os"
    #|)
    #|
    #|type Point[T any] struct {
    #|	X, Y T `json:"x"`
    #|	Tags []string
    #|}
    #|
    #|var table = map[string][]int{
    #|	"a": {1, 2,
    #|		3},
    #|	"b": []int{
    #|		4,
    #|	},
    #|}
    #|
    #|func run(a int,
    #|         b string) (int,
    #|	error) {
    #|	result := compute(a, // first
    #|		b)
    #|	other := compute(
    #|		a, b)
    #|	x := foo(a,
    #|	         b).bar(func() {
    #|		y()
    #|	})
    #|	z := [][]int{{1,
    #|	              2}, {3}}
    #|	if err := check(); err != nil {
    #|		return 0, fmt.Errorf("bad: %w",
    #|			err)
    #|	}
    #|	f := func(
    #|		p int,
    #|	) int { return p }
    #|	go func() {
    #|		defer wg.Done()
    #|	}()
    #|	for i := range xs {
    #|		/* skip */ continue
    #|	}
    #|	s := `multi
    #|  line {
    #|raw`
    #|	t := "brace } in string"
    #|	u := '{'
    #|	/* a block
    #|	   comment ( */
    #|	return len(s) + len(t) + int(u), nil
    #|}
  check_against_cm5(
    text,
    [
      "0/0", "0/-", "0/0", "2/2", "2/2", "2/0", "0/-", "0/0", "2/2", "2/2", "2/0",
      "0/-", "0/0", "2/2", "10/10", "2/2", "6/6", "6/4", "2/0", "0/-", "0/0", "9/9",
      "20/20", "2/2", "22/22", "2/2", "6/6", "2/2", "13/13", "6/6", "6/4", "2/2",
      "18/18", "2/2", "6/6", "29/29", "6/4", "2/2", "6/6", "6/4", "2/2", "6/6", "6/4",
      "2/2", "6/6", "6/4", "2/2", "P/P", "P/P", "2/2", "2/2", "2/2", "P/P", "2/2",
      "2/0",
    ],
    [],
  )
}

///|
test "Go indentation against CodeMirror 5: case and default" {
  let text =
    #|func pick(x int, ch chan int) {
    #|	switch x {
    #|	case 1:
    #|	case 2:
    #|		fmt.Println("two")
    #|	case 3, 4:
    #|		
    #|	case 5:
    #|
    #|	default:
    #|	}
    #|	switch {
    #|	case x > 0: {
    #|		y()
    #|	}
    #|	case x < 0:
    #|		z(1,
    #|			2)
    #|	default: w()
    #|	}
    #|	select {
    #|	case v := <-ch:
    #|		use(v)
    #|	case ch <- 1:
    #|	default:
    #|		// nothing
    #|	}
    #|	switch y := x.(type) { default: }
    #|	after()
    #|	L:
    #|	for {
    #|		break L
    #|	}
    #|}
  check_against_cm5(
    text,
    [
      "0/0", "2/2", "6/6", "6/4", "6/6", "6/6", "6/-", "6/6", "6/-", "6/4", "6/6",
      "2/2", "6/6", "6/6", "6/4", "6/4", "6/6", "10/10", "6/6", "6/6", "2/2", "6/6",
      "6/6", "6/6", "6/4", "6/6", "6/4", "2/2", "26/26", "26/26", "26/26", "6/6",
      "6/4", "26/25",
    ],
    [
      (11, "6/4", "`}` after an empty `default:` closes the switch"),
      (20, "6/4", "`}` after `default: w()` closes the switch"),
      (29, "2/2", "`{ default: }` closes on its line"),
      (30, "2/2", "the same"),
      (31, "2/2", "the same"),
      (34, "2/0", "the same"),
    ],
  )
}

///|
test "Go indentation against CodeMirror 5: mismatched closers and case outside a switch" {
  let text =
    #|func odd() {
    #|	a := (1 +
    #|	}
    #|	b := 2
    #|	)
    #|}
    #|case 1:
    #|}
    #|default:
    #|case 2:
    #|x := "unterminated \
    #|still string
    #|y := 1
    #|f(case
    #|)
    #|g(p.case
    #|)
  check_against_cm5(
    text,
    [
      "0/0", "2/2", "10/10", "10/10", "10/9", "2/0", "0/0", "0/0", "0/0", "0/-2",
      "0/0", "P/P", "0/0", "0/0", "2/2", "2/2", "2/2",
    ],
    [
      (
        12, "0/0", "a string ends at its line's end: Go strings cannot continue past a `\\`",
      ),
    ],
  )
}

///|
test "Go indentation against CodeMirror 5: a comment glued to an operator" {
  let text =
    #|func glued() {
    #|	i++// count {
    #|	j := 1
    #|}
  check_against_cm5(text, ["0/0", "2/2", "6/6", "6/4"], [
    (
      3, "2/2", "upstream reads `++//` as one operator, so the comment's `{` opens a block",
    ),
    (4, "2/0", "the same"),
  ])
}
