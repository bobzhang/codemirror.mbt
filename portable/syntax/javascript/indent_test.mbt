// CodeMirror 5's JavaScript indentation on samples harder than the golden
// ones, recorded from upstream's javascript.js, pinned in .repos/codemirror5,
// with an indent unit of 2 and a tab size of 4 (editor/test/cm5_indent_rows.mjs).
// Rows are `empty/actual`, as in golden/indent_cm5_data_test.mbt. Native
// agrees on every row; see the README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(tokenizer : @syntax.Tokenizer, text : String) -> Array[String] {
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
test "JavaScript indentation against CodeMirror 5" {
  let text =
    #|'use strict';
    #|const config = {
    #|  name: "demo",
    #|  nested: {
    #|    list: [1, 2,
    #|           3, 4],
    #|    fn() {
    #|      return this.name;
    #|    },
    #|  },
    #|  get value() { return 1; },
    #|  [computed + key]: true,
    #|  ...rest
    #|};
    #|let total = 1 +
    #|    2 +
    #|    3;
    #|var a = 1,
    #|    b = 2;
    #|const c = foo(bar,
    #|              baz)
    #|  .then(x => x * 2)
    #|  .catch(err => {
    #|    console.error(err);
    #|  });
    #|function outer(a, b) {
    #|  if (a)
    #|    return b;
    #|  else if (b) {
    #|    a++;
    #|  }
    #|  else
    #|    b--;
    #|  for (let i = 0; i < 10; i++) {
    #|    if (i % 2) continue;
    #|    label: while (true) {
    #|      break label;
    #|    }
    #|  }
    #|  do {
    #|    a--;
    #|  } while (a > 0);
    #|  switch (a) {
    #|    case 1:
    #|      b = 2;
    #|      break;
    #|    case 2: {
    #|      b = 3;
    #|    }
    #|    default:
    #|      b = 0;
    #|  }
    #|  try {
    #|    risky();
    #|  } catch (e) {
    #|    handle(e);
    #|  } finally {
    #|    done();
    #|  }
    #|  return a
    #|    ? b
    #|    : c;
    #|}
    #|class Animal extends Base {
    #|  static count = 0;
    #|  #secret = 1;
    #|  constructor(name) {
    #|    super(name);
    #|    this.name = name;
    #|  }
    #|  async *gen() {
    #|    yield await this.fetch();
    #|  }
    #|  get label() {
    #|    return `${this.name}: ${
    #|      this.count
    #|    }`;
    #|  }
    #|}
    #|const re = /ab+c/gi, d = x / 2 / y;
    #|const tpl = `line one
    #|line two ${value}
    #|  line three`;
    #|async function main() {
    #|  await Promise.all([
    #|    one(),
    #|    two(),
    #|  ]);
    #|  const { x, y: [z, w] = [] } = obj;
    #|  const arrow = async (p, q) => {
    #|    return p + q;
    #|  };
    #|  return new Foo.Bar(1)
    #|}
    #|/* a block
    #|   comment */
    #|export default function () {
    #|  return {
    #|    a: 1
    #|  };
    #|}
    #|export { a, b as c } from "./mod";
    #|import def, { named } from "mod";
    #|if (x) {
    #|  y();
    #|} else {
    #|  z();
    #|}
    #|foo(function () {
    #|  return 1;
    #|}, 2);
    #|var s = "string with \
    #|continuation";
    #|const obj2 = {a, b, c};
    #|while (cond)
    #|  step();
    #|x = y ? z
    #|  : w;
    #|
  let cm5 = [
    "0/0", "0/0", "2/2", "2/2", "4/4", "11/11", "4/4", "6/6", "6/4", "4/2", "2/2",
    "2/2", "2/2", "2/0", "0/0", "4/4", "4/4", "0/0", "4/4", "0/0", "14/14", "0/0",
    "0/0", "4/4", "4/2", "0/0", "2/2", "4/4", "2/2", "4/4", "4/2", "2/2", "4/4",
    "2/2", "4/4", "4/4", "6/6", "6/4", "4/2", "2/2", "4/4", "4/2", "2/2", "6/4",
    "6/6", "6/6", "6/4", "6/6", "6/4", "6/4", "6/6", "6/2", "2/2", "4/4", "4/2",
    "4/4", "4/2", "4/4", "4/2", "2/2", "2/4", "2/2", "2/0", "0/0", "2/2", "2/2",
    "2/2", "4/4", "4/4", "4/2", "2/2", "4/4", "4/2", "2/2", "4/4", "4/4", "4/2",
    "4/2", "2/0", "0/0", "0/0", "P/P", "P/P", "0/0", "2/2", "4/4", "4/4", "4/2",
    "2/2", "2/2", "4/4", "4/2", "2/2", "2/0", "0/0", "P/P", "0/0", "2/2", "4/4",
    "4/2", "2/0", "0/0", "0/0", "0/0", "2/2", "2/0", "2/2", "2/0", "0/0", "2/2",
    "2/0", "0/0", "0/0", "0/0", "0/0", "2/2", "0/0", "0/0", "0/-",
  ]
  assert_eq(rows(@javascript.mode(dialect=JavaScript).tokenizer(), text), cm5)
}

///|
test "Upstream quirks indentation against CodeMirror 5" {
  let text =
    #|x = y-->z +
    #|  1;
    #|z = a
    #|  /re/g;
    #|v = {} / 2 /
    #|  3;
    #|w = `a ${
    #|  b
    #|}`;
    #|if (a) f()
    #|else if (b) {
    #|  g()
    #|}
    #|q = a?.b
    #|  .c;
    #|import(
    #|  "m");
    #|label:
    #|for (;;) {}
    #|function f() {
    #|  return
    #|  x
    #|}
    #|(a) => a
    #|(b,
    #| c)
    #|
  let cm5 = [
    "0/0", "2/2", "0/0", "0/0", "0/0", "2/2", "0/0", "0/0", "0/0", "0/0", "0/0",
    "2/2", "2/0", "0/0", "0/2", "0/0", "2/2", "0/0", "0/0", "0/0", "2/2", "2/2",
    "2/0", "0/0", "0/0", "1/1", "0/-",
  ]
  assert_eq(rows(@javascript.mode(dialect=JavaScript).tokenizer(), text), cm5)
}

///|
test "TypeScript indentation against CodeMirror 5" {
  let text =
    #|interface Shape {
    #|  area(): number;
    #|  readonly name: string;
    #|  optional?: boolean;
    #|  [key: string]: unknown;
    #|}
    #|type Pair<T, U> = {
    #|  first: T;
    #|  second: U;
    #|};
    #|type Union =
    #|  | "a"
    #|  | "b";
    #|enum Color {
    #|  Red = 1,
    #|  Green,
    #|  Blue
    #|}
    #|const enum Flags {
    #|  None = 0,
    #|}
    #|namespace Geometry {
    #|  export const pi = 3.14;
    #|}
    #|declare module "foo" {
    #|  export function bar(x: number): string;
    #|}
    #|abstract class Base<T extends object> implements Shape {
    #|  private readonly items: T[] = [];
    #|  protected constructor(public name: string) {
    #|    super();
    #|  }
    #|  abstract area(): number;
    #|  static create<U>(x: U): Base<U> {
    #|    return null as any;
    #|  }
    #|}
    #|function generic<T>(
    #|  value: T,
    #|  other?: number,
    #|): T {
    #|  return value;
    #|}
    #|const arrow = (a: number, b: string): boolean => {
    #|  return a > 0;
    #|};
    #|let x: Array<{
    #|  id: number;
    #|}> = [];
    #|function isString(x: unknown): x is string {
    #|  return typeof x === "string";
    #|}
    #|@Component({
    #|  selector: "app",
    #|})
    #|class App {
    #|  @Input() name: string;
    #|  method(@Inject(TOKEN) dep: Dep) {
    #|    return dep;
    #|  }
    #|}
    #|const y = foo<string>(
    #|  "a",
    #|);
    #|let z = obj as unknown as Shape;
    #|export type { Shape };
    #|for (const [k, v] of Object.entries(map)) {
    #|  console.log(k, v);
    #|}
    #|
  let cm5 = [
    "0/0", "2/2", "2/2", "2/2", "2/2", "2/0", "0/0", "2/2", "2/2", "2/0", "0/0",
    "0/0", "0/0", "0/0", "2/2", "2/2", "2/2", "2/0", "0/0", "2/2", "2/0", "0/0",
    "2/2", "2/0", "0/0", "2/2", "2/0", "0/0", "2/2", "2/2", "4/4", "4/2", "2/2",
    "2/2", "4/4", "4/2", "2/0", "0/0", "2/2", "2/2", "2/0", "2/2", "2/0", "0/0",
    "2/2", "2/0", "0/0", "2/2", "2/0", "0/0", "2/2", "2/0", "0/0", "2/2", "2/0",
    "0/0", "2/2", "2/2", "4/4", "4/2", "2/0", "0/0", "2/2", "2/0", "0/0", "0/0",
    "0/0", "2/2", "2/0", "0/-",
  ]
  assert_eq(rows(@javascript.mode(dialect=TypeScript).tokenizer(), text), cm5)
}

///|
test "JSON indentation against CodeMirror 5" {
  let text =
    #|{
    #|  "a": [
    #|    1,
    #|    2
    #|  ],
    #|  "b": {"c": [
    #|    true,
    #|    null
    #|  ]},
    #|  "d": "x"
    #|}
    #|
  let cm5 = [
    "0/0", "2/2", "4/4", "4/4", "4/2", "2/2", "4/4", "4/4", "4/2", "2/2", "2/0",
    "0/-",
  ]
  assert_eq(rows(@javascript.json().tokenizer(), text), cm5)
}

///|
test "JSON-LD indentation against CodeMirror 5" {
  let text =
    #|{
    #|  "@context": {
    #|    "name": "http://schema.org/name",
    #|    "@vocab": "http://example.org/"
    #|  },
    #|  "@id": "http://example.org/x",
    #|  "@type": [
    #|    "Person"
    #|  ]
    #|}
    #|
  let cm5 = [
    "0/0", "2/2", "4/4", "4/4", "4/2", "2/2", "2/2", "4/4", "4/2", "2/0", "0/-",
  ]
  assert_eq(rows(@javascript.mode(dialect=JsonLd).tokenizer(), text), cm5)
}

///|
test "a line starting with a character no token starts with" {
  // The one known difference (see the README). Upstream reads the `\` as
  // the comment it read last, and ignores it; native reads it as the `)`,
  // which ends the `if`, so `b` is not its body. Upstream's rows are
  // ["0/0", "2/2", "2/2", "0/-"].
  let text =
    #|if (a) // c
    #|\
    #|b
    #|
  assert_eq(rows(@javascript.mode().tokenizer(), text), [
    "0/0", "2/2", "0/0", "0/-",
  ])
}
