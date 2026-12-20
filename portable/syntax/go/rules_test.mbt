///|
/// `text` re-indented with a unit of 4 (one tab), checking that
/// re-indenting again changes nothing.
fn reindent(text : String) -> String raise {
  let tokenizer = @go.mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=4, tab_size=4)
  let once = tokenizer.reindent(text, config)
  assert_eq(tokenizer.reindent(once, config), once)
  once
}

///|
/// Flush every line left.
fn flatten(text : String) -> String {
  let out = []
  for line in @syntax.lines(text) {
    out.push(@syntax.Target::new(line).after.to_owned())
  }
  out.join("\n")
}

///|
test "everyday Go, as gofmt lays it out" {
  let go =
    #|package main
    #|
    #|import (
    #|    "fmt"
    #|    "os"
    #|)
    #|
    #|type Server struct {
    #|    addr string
    #|    handlers map[string]func(w Writer, r *Request)
    #|}
    #|
    #|func (s *Server) Serve(ctx context.Context,
    #|    opts Options) error {
    #|    if err := s.listen(); err != nil {
    #|        return fmt.Errorf("listen %s: %w",
    #|            s.addr, err)
    #|    }
    #|    for {
    #|        select {
    #|        case <-ctx.Done():
    #|            return ctx.Err()
    #|        case req := <-s.queue:
    #|            go func() {
    #|                defer s.wg.Done()
    #|                s.handle(req)
    #|            }()
    #|        default:
    #|        }
    #|    }
    #|    switch kind := s.kind(); kind {
    #|    case "a", "b":
    #|        ok := kind == "a" &&
    #|            s.ready
    #|        _ = ok
    #|    }
    #|    s.log.
    #|        Info("done")
    #|    return nil
    #|}
    #|
    #|var defaults = Options{
    #|    Timeout: 10,
    #|    Retries: []int{
    #|        1, 2,
    #|    },
    #|}
  assert_eq(reindent(flatten(go)), go)
}

///|
test "electric input" {
  let electric = @go.mode().tokenizer().indent_rules().unwrap().electric()
  let cases = [
    "    }", "    )", "default:", "    case x, y:", "    case x", "    a }",
  ]
  inspect(
    cases.map(s => electric.matches(s)),
    content=(
      #|[true, true, true, true, false, false]
    ),
  )
}

///|
test "block comments and raw strings are left as they are" {
  let go =
    #|func f() {
    #|    /* one
    #|     * two
    #|     */
    #|    s := `a
    #|  b`
    #|}
  assert_eq(reindent(go), go)
}

///|
test "review cases" {
  let go =
    #|func f(r io.Reader, x ast.Node) error {
    #|    if err != nil &&
    #|        !errors.Is(err, io.EOF) {
    #|        return err
    #|    }
    #|    for i := 0; i < n &&
    #|        ok; i++ {
    #|        step(i)
    #|    }
    #|    switch x.(type) {
    #|    case *ast.Ident,
    #|        *ast.SelectorExpr:
    #|        handle(x)
    #|    case *ast.CallExpr: walk(x)
    #|        done()
    #|    default:
    #|    }
    #|Outer:
    #|    for {
    #|        for {
    #|            continue Outer
    #|        }
    #|    }
    #|    return nil
    #|}
  assert_eq(reindent(flatten(go)), go)
}
