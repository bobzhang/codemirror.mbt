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
