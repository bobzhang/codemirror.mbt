///|
fn show(source : String, dialect~ : @javascript.Dialect = JavaScript) -> String {
  let tokenizer = @javascript.mode(dialect~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "javascript" {
  inspect(
    show(
      (
        #|import fs, { readFile as read } from "node:fs"
        #|/** Doc. */
        #|export async function load({ path, retries = 3 }, ...rest) {
        #|  const [head, tail] = path.split(/[\/]+/g), n = 0x1f
        #|  let text = `file: ${path} and ${`nested ${n}`}`
        #|  return items.map(x => ({ key: x, value() { return this.key } })) / 2
        #|}
        #|class Point extends Base {
        #|  #x = 1; static from(p) { return new Point(p?.x ?? 0) }
        #|}
      ),
    ),
    content=(
      #|1|[keyword import] [variable+declaration fs][punctuation ,] [punctuation {] [variable+declaration readFile] [keyword as] [variable+declaration read] [punctuation }] [keyword from] [string "node:fs"]
      #|2|[comment+doc /** Doc. */]
      #|3|[keyword export] [keyword async] [keyword function] [function+declaration load][punctuation ({] [variable+declaration path][punctuation ,] [variable+declaration retries] [operator =] [number 3] [punctuation },] [operator ...][variable+declaration rest][punctuation )] [punctuation {]
      #|4|  [keyword const] [punctuation [][variable+declaration head][punctuation ,] [variable+declaration tail][punctuation ]] [operator =] [variable path][punctuation .][function split][punctuation (][regexp /[\/]+/g][punctuation ),] [variable+declaration n] [operator =] [number 0x1f]
      #|5|  [keyword let] [variable+declaration text] [operator =] [string `file: ][punctuation ${][variable path][punctuation }][string  and ][punctuation ${][string `nested ][punctuation ${][variable n][punctuation }][string `][punctuation }][string `]
      #|6|  [keyword return] [variable items][punctuation .][function map][punctuation (][variable+declaration x] [operator =>] [punctuation ({] [property key][punctuation :] [variable x][punctuation ,] [function+declaration value][punctuation ()] [punctuation {] [keyword return] [keyword this][punctuation .][property key] [punctuation }] [punctuation }))] [operator /] [number 2]
      #|7|[punctuation }]
      #|8|[keyword class] [type+declaration Point] [keyword extends] [variable Base] [punctuation {]
      #|9|  [property #x] [operator =] [number 1][punctuation ;] [keyword static] [function+declaration from][punctuation (][variable+declaration p][punctuation )] [punctuation {] [keyword return] [keyword new] [function Point][punctuation (][variable p][punctuation ?.][property x] [operator ??] [number 0][punctuation )] [punctuation }]
      #|10|[punctuation }]
      #|
    ),
  )
}

///|
test "typescript" {
  inspect(
    show(
      (
        #|import type { Readable } from "node:stream";
        #|export interface Shape<T> extends Base { readonly kind?: "a" | "b"; area(): number }
        #|type Pair<A = {}> = [A, string] | ((x: A) => void);
        #|enum Color { Red = 1, Green }
        #|abstract class Box<T extends object> implements Shape<T> {
        #|  private static count?: number = 0;
        #|  constructor(protected value: T) { super() }
        #|  get size(): number { return this.value as unknown as number }
        #|}
        #|function is<T,>(x: unknown): x is T { return f<T>(x) < 2 }
        #|const list: Array<string> = [], g = <T,>(y: T): T => y;
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[keyword import] [keyword type] [punctuation {] [variable+declaration Readable] [punctuation }] [keyword from] [string "node:stream"][punctuation ;]
      #|2|[keyword export] [keyword interface] [type+declaration Shape][operator <][type T][operator >] [keyword extends] [type Base] [punctuation {] [keyword readonly] [property kind][operator ?][punctuation :] [string "a"] [operator |] [string "b"][punctuation ;] [function+declaration area][punctuation ():] [type+builtin number] [punctuation }]
      #|3|[keyword type] [type+declaration Pair][operator <][type A] [operator =] [punctuation {}][operator >] [operator =] [punctuation [][type A][punctuation ,] [type+builtin string][punctuation ]] [operator |] [punctuation ((][variable+declaration x][punctuation :] [type A][punctuation )] [operator =>] [type+builtin void][punctuation );]
      #|4|[keyword enum] [type+declaration Color] [punctuation {] [variable+declaration+readonly Red] [operator =] [number 1][punctuation ,] [variable+declaration+readonly Green] [punctuation }]
      #|5|[keyword abstract] [keyword class] [type+declaration Box][operator <][type T] [keyword extends] [type+builtin object][operator >] [keyword implements] [type Shape][operator <][type T][operator >] [punctuation {]
      #|6|  [keyword private] [keyword static] [property count][operator ?][punctuation :] [type+builtin number] [operator =] [number 0][punctuation ;]
      #|7|  [function+declaration constructor][punctuation (][keyword protected] [variable+declaration value][punctuation :] [type T][punctuation )] [punctuation {] [keyword super][punctuation ()] [punctuation }]
      #|8|  [keyword get] [function+declaration size][punctuation ():] [type+builtin number] [punctuation {] [keyword return] [keyword this][punctuation .][property value] [keyword as] [type+builtin unknown] [keyword as] [type+builtin number] [punctuation }]
      #|9|[punctuation }]
      #|10|[keyword function] [function+declaration is][operator <][type T][punctuation ,][operator >][punctuation (][variable+declaration x][punctuation :] [type+builtin unknown][punctuation ):] [variable x] [keyword is] [type T] [punctuation {] [keyword return] [function f][operator <][type T][operator >][punctuation (][variable x][punctuation )] [operator <] [number 2] [punctuation }]
      #|11|[keyword const] [variable+declaration list][punctuation :] [type Array][operator <][type+builtin string][operator >] [operator =] [punctuation [],] [variable+declaration g] [operator =] [operator <][type T][punctuation ,][operator >][punctuation (][variable+declaration y][punctuation :] [type T][punctuation ):] [type T] [operator =>] [variable y][punctuation ;]
      #|
    ),
  )
}

///|
test "json" {
  inspect(
    show(
      (
        #|{"a": [1, -2.5e3, true, null], "b\n": {"c": "d\u00e9"}}
      ),
      dialect=Json,
    ),
    content=(
      #|1|[punctuation {][property "a"][punctuation :] [punctuation [][number 1][punctuation ,] [operator -][number 2.5e3][punctuation ,] [variable+builtin+readonly true][punctuation ,] [variable+builtin+readonly null][punctuation ],] [property "b\n"][punctuation :] [punctuation {][property "c"][punctuation :] [string "d][escape \u00e9][string "][punctuation }}]
      #|
    ),
  )
}

///|
test "review: escape before an unpaired high surrogate" {
  let text = StringBuilder()
  text.write_string("x = \"\\")
  text.write_char((0xD800).unsafe_to_char())
  let line = text.to_string()
  // Tokens must stay inside the line.
  let tokens = @javascript.mode().tokenizer().tokenize(line)[0]
  inspect(tokens.iter().all(t => t.end <= line.length()), content="true")
}

///|
test "review: a comparison after an as-type" {
  inspect(
    show(
      (
        #|const s = `${x as number < 10} hello`;
        #|if (x as number < 10) {}
        #|after
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[keyword const] [variable+declaration s] [operator =] [string `][punctuation ${][variable x] [keyword as] [type+builtin number] [operator <] [number 10][punctuation }][string  hello`][punctuation ;]
      #|2|[keyword if] [punctuation (][variable x] [keyword as] [type+builtin number] [operator <] [number 10][punctuation )] [punctuation {}]
      #|3|[variable after]
      #|
    ),
  )
}

///|
test "review: operators before regexes and comments" {
  inspect(
    show(
      (
        #|if (!/^\d+$/.test(s)) {}
        #|if (!/`/.test(s)) {}
        #|i++// note
        #|a+/* note */b
        #|after
      ),
    ),
    content=(
      #|1|[keyword if] [punctuation (][operator !][regexp /^\d+$/][punctuation .][function test][punctuation (][variable s][punctuation ))] [punctuation {}]
      #|2|[keyword if] [punctuation (][operator !][regexp /`/][punctuation .][function test][punctuation (][variable s][punctuation ))] [punctuation {}]
      #|3|[variable i][operator ++][comment // note]
      #|4|[variable a][operator +][comment /* note */][variable b]
      #|5|[variable after]
      #|
    ),
  )
}

///|
test "review: type arguments with strings and defaults" {
  inspect(
    show(
      (
        #|useState<"a" | "b">("a")
        #|class C { foo<T = number>(x: T) {} }
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[function useState][operator <][string "a"] [operator |] [string "b"][operator >][punctuation (][string "a"][punctuation )]
      #|2|[keyword class] [type+declaration C] [punctuation {] [function+declaration foo][operator <][type T] [operator =] [type+builtin number][operator >][punctuation (][variable+declaration x][punctuation :] [type T][punctuation )] [punctuation {}] [punctuation }]
      #|
    ),
  )
}

///|
test "review: multi-line declarations and types" {
  inspect(
    show(
      (
        #|type Result =
        #|  | Foo
        #|  | number
        #|interface Shape
        #|{
        #|  kind: string;
        #|}
        #|class Foo
        #|  extends Bar {
        #|  x = 1
        #|}
        #|let a = 1
        #|foo()
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[keyword type] [type+declaration Result] [operator =]
      #|2|  [operator |] [type Foo]
      #|3|  [operator |] [type+builtin number]
      #|4|[keyword interface] [type+declaration Shape]
      #|5|[punctuation {]
      #|6|  [property kind][punctuation :] [type+builtin string][punctuation ;]
      #|7|[punctuation }]
      #|8|[keyword class] [type+declaration Foo]
      #|9|  [keyword extends] [type Bar] [punctuation {]
      #|10|  [property x] [operator =] [number 1]
      #|11|[punctuation }]
      #|12|[keyword let] [variable+declaration a] [operator =] [number 1]
      #|13|[function foo][punctuation ()]
      #|
    ),
  )
}

///|
test "review: typing ends at array commas and interpolations" {
  inspect(
    show(
      (
        #|const arr = [x as number, foo, bar];
        #|const s = `${x as number} ${bar}`;
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[keyword const] [variable+declaration arr] [operator =] [punctuation [][variable x] [keyword as] [type+builtin number][punctuation ,] [variable foo][punctuation ,] [variable bar][punctuation ];]
      #|2|[keyword const] [variable+declaration s] [operator =] [string `][punctuation ${][variable x] [keyword as] [type+builtin number][punctuation }][string  ][punctuation ${][variable bar][punctuation }][string `][punctuation ;]
      #|
    ),
  )
}

///|
test "review: export from" {
  inspect(
    show(
      (
        #|export { a as b } from "mod";
        #|export * from "mod";
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[keyword export] [punctuation {] [variable a] [keyword as] [variable b] [punctuation }] [keyword from] [string "mod"][punctuation ;]
      #|2|[keyword export] [operator *] [keyword from] [string "mod"][punctuation ;]
      #|
    ),
  )
}

///|
test "review: async generic arrow" {
  inspect(
    show("const f = async <T,>(x: T) => x;", dialect=TypeScript),
    content=(
      #|1|[keyword const] [variable+declaration f] [operator =] [keyword async] [operator <][type T][punctuation ,][operator >][punctuation (][variable+declaration x][punctuation :] [type T][punctuation )] [operator =>] [variable x][punctuation ;]
      #|
    ),
  )
}

///|
/// Where `run` stops on each line from `expression(until)`, carrying the
/// state over line ends.
fn stops(until : @javascript.Delimiter, lines : Array[String]) -> String {
  let mut state = @javascript.expression(until)
  let out = StringBuilder::new()
  for line in lines {
    let sink = @syntax.TokenSink::new(Repair)
    let (next, stop) = @javascript.run(JavaScript, line, 0, state, sink)
    match stop {
      Hole(at) => {
        out.write_string("stop \{at}; ")
        state = @javascript.expression(until)
      }
      _ => {
        out.write_string("end; ")
        state = next
      }
    }
  }
  out.to_string()
}

///|
test "an embedded expression stops before its delimiter" {
  inspect(
    stops(Paren, ["f(a) / 2, /\\)/)", "a", "  / 2)", "`${", "  ')'", "}`)"]),
    content="stop 14; end; stop 5; end; end; stop 2; ",
  )
  inspect(
    stops(Brace, ["{a: 1}.a / 2}", "() => { throw /}/ }}"]),
    content="stop 12; stop 19; ",
  )
  inspect(
    stops(Colon, [
      "a ? b : c: x", "a?.b ?? c: x", "a ? b ? c : d : e: x", "{a: 1}:",
    ]),
    content="stop 9; stop 9; stop 17; stop 6; ",
  )
}

///|
test "review: a block after case, default or a label" {
  inspect(
    show(
      (
        #|switch (x) {
        #|  case a ? 1 : 2: { return /a/ }
        #|  default: { return /b/ }
        #|}
        #|outer: { break outer }
      ),
    ),
    content=(
      #|1|[keyword switch] [punctuation (][variable x][punctuation )] [punctuation {]
      #|2|  [keyword case] [variable a] [operator ?] [number 1] [punctuation :] [number 2][punctuation :] [punctuation {] [keyword return] [regexp /a/] [punctuation }]
      #|3|  [keyword default][punctuation :] [punctuation {] [keyword return] [regexp /b/] [punctuation }]
      #|4|[punctuation }]
      #|5|[variable outer][punctuation :] [punctuation {] [keyword break] [variable outer] [punctuation }]
      #|
    ),
  )
}

///|
test "review: a code point escape holds only hex digits" {
  inspect(
    show(
      (
        #|String.raw`\u{`; x / 2
        #|'\u{1F600}' + `\u{41}`
      ),
    ),
    content=(
      #|1|[variable String][punctuation .][property raw][string `][escape \u][string {`][punctuation ;] [variable x] [operator /] [number 2]
      #|2|[string '][escape \u{1F600}][string '] [operator +] [string `][escape \u{41}][string `]
      #|
    ),
  )
}

///|
test "review: division after a function or class expression" {
  inspect(
    show(
      (
        #|x = class { m() {} } / 2
        #|y = function () { return 6 } / 2
        #|function f() {}
        #|/re/.test(s)
      ),
    ),
    content=(
      #|1|[variable x] [operator =] [keyword class] [punctuation {] [function+declaration m][punctuation ()] [punctuation {}] [punctuation }] [operator /] [number 2]
      #|2|[variable y] [operator =] [keyword function] [punctuation ()] [punctuation {] [keyword return] [number 6] [punctuation }] [operator /] [number 2]
      #|3|[keyword function] [function+declaration f][punctuation ()] [punctuation {}]
      #|4|[regexp /re/][punctuation .][function test][punctuation (][variable s][punctuation )]
      #|
    ),
  )
}

///|
test "review: a non-breaking space ends a name" {
  inspect(
    show(
      (
        #|typeof /a/
        #|a﻿/ 2
      ),
    ),
    content=(
      #|1|[keyword typeof] [regexp /a/]
      #|2|[variable a]﻿[operator /] [number 2]
      #|
    ),
  )
}

///|
test "review: a colon after parentheses is no return type in JavaScript" {
  inspect(
    show(
      (
        #|c ? (x) : y => z
        #|case (x): y => z
      ),
    ),
    content=(
      #|1|[variable c] [operator ?] [punctuation (][variable x][punctuation )] [punctuation :] [variable+declaration y] [operator =>] [variable z]
      #|2|[keyword case] [punctuation (][variable x][punctuation ):] [variable+declaration y] [operator =>] [variable z]
      #|
    ),
  )
}

///|
test "review: a return type ends at a bracket it did not open" {
  inspect(
    show(
      (
        #|f((x): T)
        #|const g = (x): number => x
        #|h((x): { a: () => void } => x)
      ),
      dialect=TypeScript,
    ),
    content=(
      #|1|[function f][punctuation ((][variable x][punctuation ):] [variable T][punctuation )]
      #|2|[keyword const] [variable+declaration g] [operator =] [punctuation (][variable+declaration x][punctuation ):] [type+builtin number] [operator =>] [variable x]
      #|3|[function h][punctuation ((][variable+declaration x][punctuation ):] [punctuation {] [property a][punctuation :] [punctuation ()] [operator =>] [type+builtin void] [punctuation }] [operator =>] [variable x][punctuation )]
      #|
    ),
  )
}
