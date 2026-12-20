// Go's indentation rules on samples harder than the golden one. The samples
// were recorded against CodeMirror 5's go.js (pinned in .repos/codemirror5);
// the rules lay code out as gofmt does instead, so these record the rules'
// own answers, with a tab of 4 columns and an indent unit of one tab. Rows
// are `empty/actual`, as in golden/indent_cm5_data_test.mbt: the answer for
// an empty line and for the line as written. The README lists how they
// differ from upstream.

///|
/// `empty/actual` rows for `text` by the rules, as the golden comparison
/// writes them.
fn rows(text : String) -> Array[String] {
  let tokenizer = @go.mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=4, tab_size=4)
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
/// Each line of `text` after its row, with tabs shown as `→`.
fn table(text : String) -> String {
  let out = StringBuilder()
  for i, row in rows(text) {
    let line = @syntax.lines(text)[i]
      .to_owned()
      .replace_all(old="\t", new="→")
    out.write_string("\{row}\t| \{line}\n")
  }
  out.to_string()
}

///|
test "Go rules: brackets, alignment and the line a closer resets" {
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
  inspect(
    table(text),
    content=(
      #|0/0	| package main
      #|0/-	| 
      #|0/0	| import (
      #|4/4	| →"fmt"
      #|4/4	| →"os"
      #|4/0	| )
      #|0/-	| 
      #|0/0	| type Point[T any] struct {
      #|4/4	| →X, Y T `json:"x"`
      #|4/4	| →Tags []string
      #|4/0	| }
      #|0/-	| 
      #|0/0	| var table = map[string][]int{
      #|4/4	| →"a": {1, 2,
      #|8/8	| →→3},
      #|4/4	| →"b": []int{
      #|8/8	| →→4,
      #|8/4	| →},
      #|4/0	| }
      #|0/-	| 
      #|0/0	| func run(a int,
      #|4/4	|          b string) (int,
      #|4/4	| →error) {
      #|4/4	| →result := compute(a, // first
      #|8/8	| →→b)
      #|4/4	| →other := compute(
      #|8/8	| →→a, b)
      #|4/4	| →x := foo(a,
      #|8/8	| →         b).bar(func() {
      #|8/8	| →→y()
      #|8/4	| →})
      #|4/4	| →z := [][]int{{1,
      #|8/8	| →              2}, {3}}
      #|4/4	| →if err := check(); err != nil {
      #|8/8	| →→return 0, fmt.Errorf("bad: %w",
      #|12/12	| →→→err)
      #|8/4	| →}
      #|4/4	| →f := func(
      #|8/8	| →→p int,
      #|8/4	| →) int { return p }
      #|4/4	| →go func() {
      #|8/8	| →→defer wg.Done()
      #|8/4	| →}()
      #|4/4	| →for i := range xs {
      #|8/8	| →→/* skip */ continue
      #|8/4	| →}
      #|4/4	| →s := `multi
      #|P/P	|   line {
      #|P/P	| raw`
      #|4/4	| →t := "brace } in string"
      #|4/4	| →u := '{'
      #|4/4	| →/* a block
      #|P/P	| →   comment ( */
      #|4/4	| →return len(s) + len(t) + int(u), nil
      #|4/0	| }
      #|
    ),
  )
}

///|
test "Go rules: case and default" {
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
  inspect(
    table(text),
    content=(
      #|0/0	| func pick(x int, ch chan int) {
      #|4/4	| →switch x {
      #|8/4	| →case 1:
      #|8/4	| →case 2:
      #|8/8	| →→fmt.Println("two")
      #|8/4	| →case 3, 4:
      #|8/-	| →→
      #|8/4	| →case 5:
      #|8/-	| 
      #|8/4	| →default:
      #|8/4	| →}
      #|4/4	| →switch {
      #|8/4	| →case x > 0: {
      #|8/8	| →→y()
      #|8/4	| →}
      #|4/4	| →case x < 0:
      #|8/8	| →→z(1,
      #|12/12	| →→→2)
      #|8/4	| →default: w()
      #|8/4	| →}
      #|4/4	| →select {
      #|8/4	| →case v := <-ch:
      #|8/8	| →→use(v)
      #|8/4	| →case ch <- 1:
      #|8/4	| →default:
      #|8/8	| →→// nothing
      #|8/4	| →}
      #|4/4	| →switch y := x.(type) { default: }
      #|4/4	| →after()
      #|4/0	| →L:
      #|8/8	| →for {
      #|8/8	| →→break L
      #|8/4	| →}
      #|4/0	| }
      #|
    ),
  )
}

///|
test "Go rules: mismatched closers and case outside a switch" {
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
  inspect(
    table(text),
    content=(
      #|0/0	| func odd() {
      #|4/4	| →a := (1 +
      #|8/0	| →}
      #|0/0	| →b := 2
      #|4/0	| →)
      #|4/0	| }
      #|0/0	| case 1:
      #|4/0	| }
      #|0/0	| default:
      #|4/0	| case 2:
      #|4/4	| x := "unterminated \
      #|0/0	| still string
      #|0/0	| y := 1
      #|0/0	| f(case
      #|4/0	| )
      #|0/0	| g(p.case
      #|4/0	| )
      #|
    ),
  )
}

///|
test "Go rules: a comment glued to an operator" {
  let text =
    #|func glued() {
    #|	i++// count {
    #|	j := 1
    #|}
  inspect(
    table(text),
    content=(
      #|0/0	| func glued() {
      #|4/4	| →i++// count {
      #|4/4	| →j := 1
      #|4/0	| }
      #|
    ),
  )
}
