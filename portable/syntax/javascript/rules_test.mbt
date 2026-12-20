// JavaScript's and TypeScript's indentation rules, on flattened programs:
// re-indenting them must give back conventional indentation, and doing it
// again must change nothing.

///|
let config : @syntax.IndentConfig = @syntax.IndentConfig::new(
  unit=2,
  tab_size=4,
)

///|
/// `text` re-indented, checked to stay as it is when re-indented again.
fn reindent(dialect : @javascript.Dialect, text : String) -> String raise {
  let tokenizer = @javascript.mode(dialect~).tokenizer()
  let once = tokenizer.reindent(text, config)
  assert_eq(tokenizer.reindent(once, config), once)
  once
}

///|
test "JavaScript statements, blocks and continued lines" {
  let src =
    #|function f(a, b) {
    #|if (a &&
    #|b) {
    #|return a
    #|+ b;
    #|}
    #|switch (a) {
    #|case 1:
    #|foo();
    #|break;
    #|case 2: {
    #|bar();
    #|}
    #|default:
    #|baz();
    #|}
    #|const x = {
    #|a: [1, 2,
    #|3],
    #|b: c ?
    #|d :
    #|e,
    #|};
    #|fetch(url)
    #|.then(r => r.json())
    #|.then(data => {
    #|use(data);
    #|});
    #|if (x)
    #|y();
    #|else
    #|z();
    #|const total = price +
    #|tax +
    #|fee;
    #|/**
    #|* doc
    #|*/
    #|const s = `a
    #|  b`;
    #|foo(function() {
    #|x;
    #|}, 2);
    #|if (q)
    #|{
    #|r();
    #|}
    #|items.forEach(item =>
    #|process(item));
    #|return cond
    #|? yes
    #|: no;
    #|}
  inspect(
    reindent(JavaScript, src),
    content=(
      #|function f(a, b) {
      #|  if (a &&
      #|    b) {
      #|    return a
      #|      + b;
      #|  }
      #|  switch (a) {
      #|    case 1:
      #|      foo();
      #|      break;
      #|    case 2: {
      #|      bar();
      #|    }
      #|    default:
      #|      baz();
      #|  }
      #|  const x = {
      #|    a: [1, 2,
      #|      3],
      #|    b: c ?
      #|      d :
      #|      e,
      #|  };
      #|  fetch(url)
      #|    .then(r => r.json())
      #|    .then(data => {
      #|      use(data);
      #|    });
      #|  if (x)
      #|    y();
      #|  else
      #|    z();
      #|  const total = price +
      #|    tax +
      #|    fee;
      #|  /**
      #|   * doc
      #|   */
      #|  const s = `a
      #|  b`;
      #|  foo(function() {
      #|    x;
      #|  }, 2);
      #|  if (q)
      #|  {
      #|    r();
      #|  }
      #|  items.forEach(item =>
      #|    process(item));
      #|  return cond
      #|    ? yes
      #|    : no;
      #|}
    ),
  )
}

///|
test "TypeScript classes, chains and brace-less headers" {
  let src =
    #|class A extends B {
    #|/**
    #|* Doc.
    #|* @param x
    #|*/
    #|async run(x: number): Promise<void> {
    #|try {
    #|await this.go(x);
    #|} catch (e) {
    #|log(e);
    #|} finally {
    #|done();
    #|}
    #|}
    #|}
    #|promise.then(function() {
    #|a();
    #|}).catch(err => {
    #|b(err);
    #|});
    #|const f = () => ({
    #|a: 1,
    #|});
    #|if (a) {
    #|x();
    #|} else if (b) {
    #|y();
    #|} else {
    #|z();
    #|}
    #|foo(a, // {
    #|b);
    #|interface I {
    #|a: string;
    #|b: Array<string>
    #|c: number
    #|}
    #|const t = `x ${
    #|y
    #|} z`;
    #|for (const k of ks)
    #|use(k);
    #|done();
    #|while (x) x--;
    #|next();
    #|let v =
    #|compute();
    #|after();
    #|export default {
    #|name: "x",
    #|};
  inspect(
    reindent(TypeScript, src),
    content=(
      #|class A extends B {
      #|  /**
      #|   * Doc.
      #|   * @param x
      #|   */
      #|  async run(x: number): Promise<void> {
      #|    try {
      #|      await this.go(x);
      #|    } catch (e) {
      #|      log(e);
      #|    } finally {
      #|      done();
      #|    }
      #|  }
      #|}
      #|promise.then(function() {
      #|  a();
      #|}).catch(err => {
      #|  b(err);
      #|});
      #|const f = () => ({
      #|  a: 1,
      #|});
      #|if (a) {
      #|  x();
      #|} else if (b) {
      #|  y();
      #|} else {
      #|  z();
      #|}
      #|foo(a, // {
      #|  b);
      #|interface I {
      #|  a: string;
      #|  b: Array<string>
      #|  c: number
      #|}
      #|const t = `x ${
      #|  y
      #|} z`;
      #|for (const k of ks)
      #|  use(k);
      #|done();
      #|while (x) x--;
      #|next();
      #|let v =
      #|  compute();
      #|after();
      #|export default {
      #|  name: "x",
      #|};
    ),
  )
}

///|
/// The answer for `target` as the line after `above`'s lines: a column,
/// or `P` for `Pass`.
fn answer(above : String, target : String) -> String {
  let tokenizer = @javascript.mode().tokenizer()
  let sink = @syntax.TokenSink::new(Repair)
  let lines : Array[@syntax.Above] = []
  let mut state = tokenizer.initial
  for line in @syntax.lines(above) {
    lines.push({ text: line, from: 0, before: state, })
    state = tokenizer.tokenize_line(line, state, sink)
    sink.clear()
  }
  let mut k = lines.length()
  let nearest_first = Iter(() => {
    guard k > 0 else { return None }
    k -= 1
    Some(lines[k])
  })
  match tokenizer.indent(target, state, nearest_first, config) {
    Some(Column(n)) => n.to_string()
    Some(Pass) => "P"
    Some(Default) => "D"
    Some(Keep) => "K"
    None => "none"
  }
}

///|
test "Enter and typed closers" {
  // After an opener, a closer goes back to its opener's line.
  inspect(answer("  foo(a, {", ""), content="4")
  inspect(answer("  foo(a, {\n    b: 1,", "})"), content="2")
  // A blank line between does not matter.
  inspect(answer("if (x) {\n\n", "y();"), content="2")
  // The first line, and a line after a finished statement.
  inspect(answer("", "x();"), content="0")
  inspect(answer("  x();", ""), content="2")
  // A `case` label goes one level inside its switch, wherever the lines
  // above it are.
  inspect(
    answer("switch (x) {\n  case 1: {\n    a();\n  }", "case 2:"),
    content="2",
  )
}

///|
test "lines inside a block comment or a template string are kept" {
  inspect(answer("/* a", "b */"), content="P")
  inspect(answer("  /**\n   * a", "* b"), content="3")
  inspect(answer("const s = `a", "b`;"), content="P")
  // Code inside `${` is indented.
  inspect(answer("const s = `a ${", "b"), content="2")
}

///|
test "spreads, ternaries, signed numbers and generator methods" {
  let src =
    #|const out = xs
    #|.filter(Boolean)
    #|.map(x => ({
    #|...x,
    #|ok: x.ok ?
    #|1 :
    #|0,
    #|}));
    #|const m = [
    #|-1,
    #|-2,
    #|];
    #|const total = price
    #|+ tax
    #|- discount;
    #|class G {
    #|*items() {
    #|yield 1;
    #|}
    #|}
    #|done();
  inspect(
    reindent(JavaScript, src),
    content=(
      #|const out = xs
      #|  .filter(Boolean)
      #|  .map(x => ({
      #|    ...x,
      #|    ok: x.ok ?
      #|      1 :
      #|      0,
      #|  }));
      #|const m = [
      #|  -1,
      #|  -2,
      #|];
      #|const total = price
      #|  + tax
      #|  - discount;
      #|class G {
      #|  *items() {
      #|    yield 1;
      #|  }
      #|}
      #|done();
    ),
  )
}

///|
test "JSON nests by brackets" {
  let src =
    #|{
    #|"a": [
    #|1,
    #|{"b": 2}
    #|],
    #|"c": {}
    #|}
  inspect(
    @javascript.json().tokenizer().reindent(src, config),
    content=(
      #|{
      #|  "a": [
      #|    1,
      #|    {"b": 2}
      #|  ],
      #|  "c": {}
      #|}
    ),
  )
}

///|
test "review cases" {
  // A comment does not end a brace-less body.
  inspect(
    reindent(JavaScript, "if (ready)\n// why\nrun();\nnext();"),
    content="if (ready)\n  // why\n  run();\nnext();",
  )
  // Code after a template string closes counts.
  inspect(
    reindent(JavaScript, "db.query(`\n  SELECT 1\n`);\nnext();"),
    content="db.query(`\n  SELECT 1\n`);\nnext();",
  )
  // Re-indenting keeps a template string's blank lines.
  inspect(
    reindent(JavaScript, "const s = `a\n   \nb`;"),
    content="const s = `a\n   \nb`;",
  )
  // Optional chaining continues a statement.
  inspect(
    reindent(JavaScript, "const x = obj\n?.a\n?.b;"),
    content="const x = obj\n  ?.a\n  ?.b;",
  )
  // A nested generic ends a member, not a statement.
  inspect(
    reindent(
      TypeScript,
      "interface I {\ndata: Promise<Array<T>>\nnext: number\n}",
    ),
    content="interface I {\n  data: Promise<Array<T>>\n  next: number\n}",
  )
  // While a call is unfinished, a block's closer still finds the block.
  inspect(answer("function f() {\n  foo(", "}"), content="0")
  // `}, {` lines are their own anchors.
  inspect(
    reindent(JavaScript, "f({\na: 1,\n}, {\nb: 2,\n}, {\nc: 3,\n});\nnext();"),
    content="f({\n  a: 1,\n}, {\n  b: 2,\n}, {\n  c: 3,\n});\nnext();",
  )
}
