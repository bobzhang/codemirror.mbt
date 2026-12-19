///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "markdown" => Some(@markdown.mode().tokenizer())
    "htmlmixed" => Some(@htmlmixed.mode(resolve~).tokenizer())
    _ => None
  }
}

///|
fn show(source : String) -> String {
  let tokenizer = @pug.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "pug" {
  inspect(
    show(
      (
        #|doctype html
        #|html(lang="en")
        #|  head
        #|    title= pageTitle
        #|    script(type='text/javascript').
        #|      if (foo) { bar(1 + 5) }
        #|    style.
        #|      body { color: red }
        #|  body
        #|    // a comment
        #|      continued comment
        #|    h1#main.big.red(class=active ? 'on' : 'off', data-x={a: [1, 2]}) Pug - #{name}
        #|    extends layout
        #|    block append content
        #|    include:markdown-it article.md
        #|    mixin list(items)
        #|    +list(['a', 'b'])
        #|    +#{dyn}(x)
        #|    +named(a=1)
        #|    each item, i in items
        #|      li= item
        #|    case friends
        #|      when 0: p none
        #|      default: p many
        #|    if user.admin
        #|      p Admin
        #|    else if x
        #|      | plain text #{interp}
        #|    - var x = 1
        #|    != raw
        #|    a(href='/x')&attributes({'data-y': 1})
        #|    <div class="raw">html</div>
        #|    p.
        #|      dotted text
        #|    :markdown
        #|      # heading
        #|
        #|      text
        #|    while n < 4
        #|    yield
      ),
    ),
    content=(
      #|1|[meta doctype html]
      #|2|[tag html][punctuation (][attribute lang][operator =][string "en"][punctuation )]
      #|3|  [tag head]
      #|4|    [tag title][punctuation =] [variable pageTitle]
      #|5|    [tag script][punctuation (][attribute type][operator =][string 'text/javascript'][punctuation ).]
      #|6|      [keyword if] [punctuation (][variable foo][punctuation )] [punctuation {] [function bar][punctuation (][number 1] [operator +] [number 5][punctuation )] [punctuation }]
      #|7|    [tag style][punctuation .]
      #|8|      [tag body] [punctuation {] [property color][punctuation :] [variable+builtin+readonly red] [punctuation }]
      #|9|  [tag body]
      #|10|    [comment // a comment]
      #|11|      [comment continued comment]
      #|12|    [tag h1][attribute #main.big.red][punctuation (][attribute class][operator =][variable active] [operator ?] [string 'on'] [punctuation :] [string 'off'][punctuation ,] [attribute data-x][operator =][punctuation {][property a][punctuation :] [punctuation [][number 1][punctuation ,] [number 2][punctuation ]})][string  Pug - #{name}]
      #|13|    [keyword extends] [string layout]
      #|14|    [keyword block append] [variable content]
      #|15|    [keyword include][string :markdown-it article.md]
      #|16|    [keyword mixin] [function list][punctuation (][variable items][punctuation )]
      #|17|    [variable +list][punctuation ([][string 'a'][punctuation ,] [string 'b'][punctuation ])]
      #|18|    [punctuation +#{][variable dyn][punctuation }(][variable x][punctuation )]
      #|19|    [variable +named][punctuation (][attribute a][operator =][number 1][punctuation )]
      #|20|    [keyword each] [variable item, i] [keyword in] [variable items]
      #|21|      [tag li][punctuation =] [variable item]
      #|22|    [keyword case] [variable friends]
      #|23|      [keyword when] [number 0][punctuation :] [tag p][string  none]
      #|24|      [keyword default][punctuation :] [tag p][string  many]
      #|25|    [keyword if] [variable user][punctuation .][property admin]
      #|26|      [tag p][string  Admin]
      #|27|    [keyword else if] [variable x]
      #|28|      [string | plain text #{interp}]
      #|29|    [punctuation -] [keyword var] [variable+declaration x] [operator =] [number 1]
      #|30|    [punctuation !=] [variable raw]
      #|31|    [tag a][punctuation (][attribute href][operator =][string '/x'][punctuation )][keyword &attributes][punctuation ({][string 'data-y'][punctuation :] [number 1][punctuation })]
      #|32|    [punctuation <][tag div] [attribute class][operator =][string "raw"][punctuation >]html[punctuation </][tag div][punctuation >]
      #|33|    [tag p][punctuation .]
      #|34|      [string dotted text]
      #|35|    [meta :markdown]
      #|36|      [heading # heading]
      #|37|
      #|38|      text
      #|39|    [keyword while] [variable n] [operator <] [number 4]
      #|40|    [keyword yield]
      #|
    ),
  )
}

///|
test "attributes" {
  inspect(
    show(
      (
        #|a(a b c)
        #|a(x=1 y="2", z=f(1, 2) checked)
        #|a(x=new Foo y=a.b c=a ? b
        #|  : c, d=`t
        #|  u` e)
        #|a(x!='raw' y)
        #|script(type="text/template").
        #|  plain
        #|p #{a + {b: 1}.b} c
        #|p #{a +
        #|  b}
        #|+m(a,
        #|  b) text
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute a b c][punctuation )]
      #|2|[tag a][punctuation (][attribute x][operator =][number 1] [attribute y][operator =][string "2"][punctuation ,] [attribute z][operator =][function f][punctuation (][number 1][punctuation ,] [number 2][punctuation )] [attribute checked][punctuation )]
      #|3|[tag a][punctuation (][attribute x][operator =][keyword new] [variable Foo] [attribute y][operator =][variable a][punctuation .][property b] [attribute c][operator =][variable a] [operator ?] [variable b]
      #|4|  [punctuation :] [variable c][punctuation ,] [attribute d][operator =][string `t]
      #|5|[string   u`] [attribute e][punctuation )]
      #|6|[tag a][punctuation (][attribute x][operator !=][string 'raw'] [attribute y][punctuation )]
      #|7|[tag script][punctuation (][attribute type][operator =][string "text/template"][punctuation ).]
      #|8|  [string plain]
      #|9|[tag p][string  #{a + {b: 1}.b} c]
      #|10|[tag p][string  #{a +]
      #|11|  [tag b]}
      #|12|[variable +m][punctuation (][variable a][punctuation ,]
      #|13|  [variable b][punctuation )][string  text]
      #|
    ),
  )
}

///|
test "a script's type is its type value's last string" {
  // As in CodeMirror: on any line of the attributes, before or after other
  // attributes; JavaScript when the type is a JavaScript MIME type, in any
  // case, and when the value is not a string.
  inspect(
    show(
      (
        #|script(type="text/javascript", defer).
        #|  var x = 1
        #|script(
        #|  type="TEXT/JavaScript"
        #|).
        #|  var y = 2
        #|script(type=kind).
        #|  var z = 3
        #|script(type
        #|  ="text/plain").
        #|    plain
        #|script(type="module").
        #|  plain
      ),
    ),
    content=(
      #|1|[tag script][punctuation (][attribute type][operator =][string "text/javascript"][punctuation ,] [attribute defer][punctuation ).]
      #|2|  [keyword var] [variable+declaration x] [operator =] [number 1]
      #|3|[tag script][punctuation (]
      #|4|  [attribute type][operator =][string "TEXT/JavaScript"]
      #|5|[punctuation ).]
      #|6|  [keyword var] [variable+declaration y] [operator =] [number 2]
      #|7|[tag script][punctuation (][attribute type][operator =][variable kind][punctuation ).]
      #|8|  [keyword var] [variable+declaration z] [operator =] [number 3]
      #|9|[tag script][punctuation (][attribute type]
      #|10|  [operator =][string "text/plain"][punctuation ).]
      #|11|    [string plain]
      #|12|[tag script][punctuation (][attribute type][operator =][string "module"][punctuation ).]
      #|13|  [string plain]
      #|
    ),
  )
}

///|
test "an attribute value may end in a postfix operator or a property" {
  inspect(
    show(
      (
        #|a(x=a++, y=2)
        #|a(x=b-- y=2)
        #|a(x=obj.delete y=2)
        #|a(x=o?.new y=2)
        #|a(x=typeof y=2)
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute x][operator =][variable a][operator ++][punctuation ,] [attribute y][operator =][number 2][punctuation )]
      #|2|[tag a][punctuation (][attribute x][operator =][variable b][operator --] [attribute y][operator =][number 2][punctuation )]
      #|3|[tag a][punctuation (][attribute x][operator =][variable obj][punctuation .][property delete] [attribute y][operator =][number 2][punctuation )]
      #|4|[tag a][punctuation (][attribute x][operator =][variable o][punctuation ?.][property new] [attribute y][operator =][number 2][punctuation )]
      #|5|[tag a][punctuation (][attribute x][operator =][keyword typeof] [variable y][operator =][number 2][punctuation )]
      #|
    ),
  )
}

///|
test "brackets in template literals and comments do not count" {
  inspect(
    show(
      (
        #|+m(`a
        #|)`)
        #|+n(1, // )
        #|  2)
        #|+o(1, /*
        #| ) */ 2)
        #|#{`a
        #|}`} b
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][string `a]
      #|2|[string )`][punctuation )]
      #|3|[variable +n][punctuation (][number 1][punctuation ,] [comment // )]
      #|4|  [number 2][punctuation )]
      #|5|[variable +o][punctuation (][number 1][punctuation ,] [comment /*]
      #|6|[comment  ) */] [number 2][punctuation )]
      #|7|[punctuation #{][string `a]
      #|8|[string }`][punctuation }][string  b]
      #|9|[tag p][string  after]
      #|
    ),
  )
}

///|
test "a slash in a regular expression starts no comment" {
  // Each line after JavaScript is Pug again.
  inspect(
    show(
      (
        #|+m(s.replace(/https:\/\//, ''))
        #|p after
        #|+m(/a\/*/.test(s))
        #|p after
        #|#{/a\//.test(s)}
        #|p after
        #|+m(a / b, c / d)
        #|p after
        #|+n(f(/[)/]/))
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][variable s][punctuation .][function replace][punctuation (][regexp /https:\/\//][punctuation ,] [string ''][punctuation ))]
      #|2|[tag p][string  after]
      #|3|[variable +m][punctuation (][regexp /a\/*/][punctuation .][function test][punctuation (][variable s][punctuation ))]
      #|4|[tag p][string  after]
      #|5|[punctuation #{][regexp /a\//][punctuation .][function test][punctuation (][variable s][punctuation )}]
      #|6|[tag p][string  after]
      #|7|[variable +m][punctuation (][variable a] [operator /] [variable b][punctuation ,] [variable c] [operator /] [variable d][punctuation )]
      #|8|[tag p][string  after]
      #|9|[variable +n][punctuation (][function f][punctuation (][regexp /[)/]/][punctuation ))]
      #|10|[tag p][string  after]
      #|
    ),
  )
}

///|
test "when's colon is outside strings and comments" {
  inspect(
    show(
      (
        #|case x
        #|  when 1 // : p not a tag
        #|  when 1 /* : */: p ok
        #|  when "a:b": p ok
      ),
    ),
    content=(
      #|1|[keyword case] [variable x]
      #|2|  [keyword when] [number 1] [comment // : p not a tag]
      #|3|  [keyword when] [number 1] [comment /* : */][punctuation :] [tag p][string  ok]
      #|4|  [keyword when] [string "a:b"][punctuation :] [tag p][string  ok]
      #|
    ),
  )
}

///|
test "a template literal's ${...} holds code" {
  inspect(
    show(
      (
        #|+m(`a ${`)`}`)
        #|p after
        #|+m(`a ${"`"}`)
        #|p after
        #|#{`${ {a: 1}.a }`}
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][string `a ][punctuation ${][string `)`][punctuation }][string `][punctuation )]
      #|2|[tag p][string  after]
      #|3|[variable +m][punctuation (][string `a ][punctuation ${][string "`"][punctuation }][string `][punctuation )]
      #|4|[tag p][string  after]
      #|5|[punctuation #{][string `][punctuation ${] [punctuation {][property a][punctuation :] [number 1][punctuation }.][property a] [punctuation }][string `][punctuation }]
      #|6|[tag p][string  after]
      #|
    ),
  )
}

///|
test "a property after a dot may follow spaces or a line break" {
  inspect(
    show(
      (
        #|a(x=obj. delete y=2)
        #|a(x=obj.
        #|  delete y=2)
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute x][operator =][variable obj][punctuation .] [property delete] [attribute y][operator =][number 2][punctuation )]
      #|2|[tag a][punctuation (][attribute x][operator =][variable obj][punctuation .]
      #|3|  [property delete] [attribute y][operator =][number 2][punctuation )]
      #|
    ),
  )
}

///|
test "a template literal's ${...} may span lines" {
  // Each line after JavaScript is Pug again.
  inspect(
    show(
      (
        #|+m(`hello ${
        #|  name
        #|}`)
        #|p after
        #|#{`hello ${
        #|  name
        #|}`}
        #|p after
        #|+m(`a ${ `b ${
        #|  c
        #|} d` } e`)
        #|p after
        #|#{`a ${ `b ${
        #|  {c: 1}.c
        #|} d` } e`}
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][string `hello ][punctuation ${]
      #|2|  [variable name]
      #|3|[punctuation }][string `][punctuation )]
      #|4|[tag p][string  after]
      #|5|[punctuation #{][string `hello ][punctuation ${]
      #|6|  [variable name]
      #|7|[punctuation }][string `][punctuation }]
      #|8|[tag p][string  after]
      #|9|[variable +m][punctuation (][string `a ][punctuation ${] [string `b ][punctuation ${]
      #|10|  [variable c]
      #|11|[punctuation }][string  d`] [punctuation }][string  e`][punctuation )]
      #|12|[tag p][string  after]
      #|13|[punctuation #{][string `a ][punctuation ${] [string `b ][punctuation ${]
      #|14|  [punctuation {][property c][punctuation :] [number 1][punctuation }.][property c]
      #|15|[punctuation }][string  d`] [punctuation }][string  e`][punctuation }]
      #|16|[tag p][string  after]
      #|
    ),
  )
}

///|
test "division follows an operand, whatever came before" {
  // Each line after JavaScript is Pug again.
  inspect(
    show(
      (
        #|+m(a++ / 2)
        #|p after
        #|#{a-- / 2}
        #|p after
        #|+m({valueOf() { return 4 }} / 2)
        #|p after
        #|+m(`${ {} / 2 }`)
        #|p after
        #|#{`${ {a: 1,} / 2 }`}
        #|p after
        #|+m(obj.in / 2)
        #|p after
        #|+m(obj.delete / 2)
        #|p after
        #|+m(of / 2)
        #|p after
        #|+m(a
        #|  / 2)
        #|p after
        #|#{a
        #|  / 2}
        #|p after
        #|+m({a: 1}.a / 2, ({}) / 2)
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][variable a][operator ++] [operator /] [number 2][punctuation )]
      #|2|[tag p][string  after]
      #|3|[punctuation #{][variable a][operator --] [operator /] [number 2][punctuation }]
      #|4|[tag p][string  after]
      #|5|[variable +m][punctuation ({][function+declaration valueOf][punctuation ()] [punctuation {] [keyword return] [number 4] [punctuation }}] [operator /] [number 2][punctuation )]
      #|6|[tag p][string  after]
      #|7|[variable +m][punctuation (][string `][punctuation ${] [punctuation {}] [operator /] [number 2] [punctuation }][string `][punctuation )]
      #|8|[tag p][string  after]
      #|9|[punctuation #{][string `][punctuation ${] [punctuation {][property a][punctuation :] [number 1][punctuation ,}] [operator /] [number 2] [punctuation }][string `][punctuation }]
      #|10|[tag p][string  after]
      #|11|[variable +m][punctuation (][variable obj][punctuation .][property in] [operator /] [number 2][punctuation )]
      #|12|[tag p][string  after]
      #|13|[variable +m][punctuation (][variable obj][punctuation .][property delete] [operator /] [number 2][punctuation )]
      #|14|[tag p][string  after]
      #|15|[variable +m][punctuation (][variable of] [operator /] [number 2][punctuation )]
      #|16|[tag p][string  after]
      #|17|[variable +m][punctuation (][variable a]
      #|18|  [operator /] [number 2][punctuation )]
      #|19|[tag p][string  after]
      #|20|[punctuation #{][variable a]
      #|21|  [operator /] [number 2][punctuation }]
      #|22|[tag p][string  after]
      #|23|[variable +m][punctuation ({][property a][punctuation :] [number 1][punctuation }.][property a] [operator /] [number 2][punctuation ,] [punctuation ({})] [operator /] [number 2][punctuation )]
      #|24|[tag p][string  after]
      #|
    ),
  )
}

///|
test "a regular expression may follow throw, else and do" {
  // Each line after JavaScript is Pug again.
  inspect(
    show(
      (
        #|+m(() => { throw /a\// })
        #|p after
        #|+m(() => { if (x) f(); else /a\/*/.test(s) })
        #|p after
        #|+m(() => { do /a\//.test(s); while (0) })
        #|p after
        #|#{/[}]\}/.test(s)}
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (()] [operator =>] [punctuation {] [keyword throw] [regexp /a\//] [punctuation })]
      #|2|[tag p][string  after]
      #|3|[variable +m][punctuation (()] [operator =>] [punctuation {] [keyword if] [punctuation (][variable x][punctuation )] [function f][punctuation ();] [keyword else] [regexp /a\/*/][punctuation .][function test][punctuation (][variable s][punctuation )] [punctuation })]
      #|4|[tag p][string  after]
      #|5|[variable +m][punctuation (()] [operator =>] [punctuation {] [keyword do] [regexp /a\//][punctuation .][function test][punctuation (][variable s][punctuation );] [keyword while] [punctuation (][number 0][punctuation )] [punctuation })]
      #|6|[tag p][string  after]
      #|7|[punctuation #{][regexp /[}]\}/][punctuation .][function test][punctuation (][variable s][punctuation )}]
      #|8|[tag p][string  after]
      #|
    ),
  )
}

///|
test "when's colon follows the whole expression" {
  // The `:` of a ternary is the expression's, `?.` and `??` open none.
  inspect(
    show(
      (
        #|case x
        #|  when a++ / 2: p ok
        #|  when {} / 2: p ok
        #|  when obj.of / 2: p ok
        #|  when a ? b : c: p ok
        #|  when a?.b ?? c: p ok
        #|  when a ? b ? c : d : e: p ok
      ),
    ),
    content=(
      #|1|[keyword case] [variable x]
      #|2|  [keyword when] [variable a][operator ++] [operator /] [number 2][punctuation :] [tag p][string  ok]
      #|3|  [keyword when] [punctuation {}] [operator /] [number 2][punctuation :] [tag p][string  ok]
      #|4|  [keyword when] [variable obj][punctuation .][property of] [operator /] [number 2][punctuation :] [tag p][string  ok]
      #|5|  [keyword when] [variable a] [operator ?] [variable b] [punctuation :] [variable c][punctuation :] [tag p][string  ok]
      #|6|  [keyword when] [variable a][punctuation ?.][property b] [operator ??] [variable c][punctuation :] [tag p][string  ok]
      #|7|  [keyword when] [variable a] [operator ?] [variable b] [operator ?] [variable c] [punctuation :] [variable d] [punctuation :] [variable e][punctuation :] [tag p][string  ok]
      #|
    ),
  )
}

///|
test "a line may hold several embedded expressions" {
  // Each embed ends where its own delimiter does.
  inspect(
    show(
      (
        #|+#{name}(a / 2, `${b}`)
        #|a(x=f(y) / 2 y=`${z}` z={a: 1}.a / 2) text
        #|+m(a / 2)(b=1) text
        #|p after
      ),
    ),
    content=(
      #|1|[punctuation +#{][variable name][punctuation }(][variable a] [operator /] [number 2][punctuation ,] [string `][punctuation ${][variable b][punctuation }][string `][punctuation )]
      #|2|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][variable y][punctuation )] [operator /] [number 2] [attribute y][operator =][string `][punctuation ${][variable z][punctuation }][string `] [attribute z][operator =][punctuation {][property a][punctuation :] [number 1][punctuation }.][property a] [operator /] [number 2][punctuation )][string  text]
      #|3|[variable +m][punctuation (][variable a] [operator /] [number 2][punctuation )(][attribute b][operator =][number 1][punctuation )][string  text]
      #|4|[tag p][string  after]
      #|
    ),
  )
}

///|
test "JavaScript never reads past when's colon" {
  // Lookahead stops at the colon, and a non-breaking space is a space.
  inspect(
    show(
      (
        #|case y
        #|  when ([/a\//].length): p a => b
        #|  when (x): p a => b
        #|  when typeof /:/.source: p ok
        #|p after
      ),
    ),
    content=(
      #|1|[keyword case] [variable y]
      #|2|  [keyword when] [punctuation ([][regexp /a\//][punctuation ].][property length][punctuation ):] [tag p][string  a => b]
      #|3|  [keyword when] [punctuation (][variable x][punctuation ):] [tag p][string  a => b]
      #|4|  [keyword when] [keyword typeof] [regexp /:/][punctuation .][property source][punctuation :] [tag p][string  ok]
      #|5|[tag p][string  after]
      #|
    ),
  )
}

///|
test "mixin arguments with => or == are JavaScript" {
  // Named attributes need a lone `=`; JavaScript finds the `)` an attribute value ends at.
  inspect(
    show(
      (
        #|+m(x => /\(/.test(x))
        #|p after
        #|+m(a == b)
        #|p after
        #|+m(x=1)
        #|p after
        #|a(x=/\(/.test(y))
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][variable+declaration x] [operator =>] [regexp /\(/][punctuation .][function test][punctuation (][variable x][punctuation ))]
      #|2|[tag p][string  after]
      #|3|[variable +m][punctuation (][variable a] [operator ==] [variable b][punctuation )]
      #|4|[tag p][string  after]
      #|5|[variable +m][punctuation (][attribute x][operator =][number 1][punctuation )]
      #|6|[tag p][string  after]
      #|7|[tag a][punctuation (][attribute x][operator =][regexp /\(/][punctuation .][function test][punctuation (][variable y][punctuation ))]
      #|8|[tag p][string  after]
      #|
    ),
  )
}

///|
test "JavaScript's lookahead stays inside an embedded expression" {
  // Each line after JavaScript is Pug again.
  inspect(
    show(
      (
        #|#{([/\(\//].length)} => b
        #|p after
        #|case y
        #|  when ([/\(\//].length): p ) => b
        #|p after
        #|+m(f(g(1), (2 + 3) * 4), [(5)], (a) => a)
        #|p after
        #|#{String.raw`\u{`}
        #|p after
      ),
    ),
    content=(
      #|1|[punctuation #{([][regexp /\(\//][punctuation ].][property length][punctuation )}][string  => b]
      #|2|[tag p][string  after]
      #|3|[keyword case] [variable y]
      #|4|  [keyword when] [punctuation ([][regexp /\(\//][punctuation ].][property length][punctuation ):] [tag p][string  ) => b]
      #|5|[tag p][string  after]
      #|6|[variable +m][punctuation (][function f][punctuation (][function g][punctuation (][number 1][punctuation ),] [punctuation (][number 2] [operator +] [number 3][punctuation )] [operator *] [number 4][punctuation ),] [punctuation [(][number 5][punctuation )],] [punctuation (][variable a][punctuation )] [operator =>] [variable a][punctuation )]
      #|7|[tag p][string  after]
      #|8|[punctuation #{][variable String][punctuation .][property raw][string `][escape \u][string {`][punctuation }]
      #|9|[tag p][string  after]
      #|
    ),
  )
}

///|
test "any JavaScript white space ends a word" {
  // The space after `return` is U+2003; the next line is Pug again.
  inspect(
    show(
      (
        #|+m(x => { return /a\//.test(x) })
        #|p after
      ),
    ),
    content=(
      #|1|[variable +m][punctuation (][variable+declaration x] [operator =>] [punctuation {] [keyword return] [regexp /a\//][punctuation .][function test][punctuation (][variable x][punctuation )] [punctuation })]
      #|2|[tag p][string  after]
      #|
    ),
  )
}

///|
test "an attribute value's regular expression may hold brackets and quotes" {
  // Each line after the attributes is Pug again.
  inspect(
    show(
      (
        #|a(x=/\)/.test(s) title="ok") link
        #|p after
        #|a(x=/[)"] b/.test(s) y=1) link
        #|p after
        #|a(x=a / 2 y=b / 3) link
        #|p after
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute x][operator =][regexp /\)/][punctuation .][function test][punctuation (][variable s][punctuation )] [attribute title][operator =][string "ok"][punctuation )][string  link]
      #|2|[tag p][string  after]
      #|3|[tag a][punctuation (][attribute x][operator =][regexp /[)"] b/][punctuation .][function test][punctuation (][variable s][punctuation )] [attribute y][operator =][number 1][punctuation )][string  link]
      #|4|[tag p][string  after]
      #|5|[tag a][punctuation (][attribute x][operator =][variable a] [operator /] [number 2] [attribute y][operator =][variable b] [operator /] [number 3][punctuation )][string  link]
      #|6|[tag p][string  after]
      #|
    ),
  )
}

///|
test "a regular expression in an attribute value balances its parentheses" {
  // Each line after the attributes is Pug again.
  inspect(
    show(
      (
        #|a(href=/a) price/day
        #|p after
        #|a(x=of/2 y=b/3) link
        #|p after
        #|a(x=f(/\)/) title="ok") link
        #|p after
        #|a(x=typeof /\)/.test(s) title="ok") link
        #|p after
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute href][operator =/][variable a][punctuation )][string  price/day]
      #|2|[tag p][string  after]
      #|3|[tag a][punctuation (][attribute x][operator =][variable of][operator /][number 2] [attribute y][operator =][variable b][operator /][number 3][punctuation )][string  link]
      #|4|[tag p][string  after]
      #|5|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][regexp /\)/][punctuation )] [attribute title][operator =][string "ok"][punctuation )][string  link]
      #|6|[tag p][string  after]
      #|7|[tag a][punctuation (][attribute x][operator =][keyword typeof] [regexp /\)/][punctuation .][function test][punctuation (][variable s][punctuation )] [attribute title][operator =][string "ok"][punctuation )][string  link]
      #|8|[tag p][string  after]
      #|
    ),
  )
}

///|
test "attribute values read the same at any depth" {
  // Each value ends before `y=1`, at the top level, in a call and in an array.
  inspect(
    show(
      (
        #|a(x=/\)/.test(s) y=1) link
        #|a(x=/[)]/.test(s) y=1) link
        #|a(x=a / 2 y=1) link
        #|a(x=of/2 y=1) link
        #|a(x=f(/\)/.test(s)) y=1) link
        #|a(x=f(/[)]/.test(s)) y=1) link
        #|a(x=f(a / 2) y=1) link
        #|a(x=f(of/2) y=1) link
        #|a(x=[/\)/.test(s)] y=1) link
        #|a(x=[/[)]/.test(s)] y=1) link
        #|a(x=[a / 2] y=1) link
        #|a(x=[of/2] y=1) link
        #|p after
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute x][operator =][regexp /\)/][punctuation .][function test][punctuation (][variable s][punctuation )] [attribute y][operator =][number 1][punctuation )][string  link]
      #|2|[tag a][punctuation (][attribute x][operator =][regexp /[)]/][punctuation .][function test][punctuation (][variable s][punctuation )] [attribute y][operator =][number 1][punctuation )][string  link]
      #|3|[tag a][punctuation (][attribute x][operator =][variable a] [operator /] [number 2] [attribute y][operator =][number 1][punctuation )][string  link]
      #|4|[tag a][punctuation (][attribute x][operator =][variable of][operator /][number 2] [attribute y][operator =][number 1][punctuation )][string  link]
      #|5|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][regexp /\)/][punctuation .][function test][punctuation (][variable s][punctuation ))] [attribute y][operator =][number 1][punctuation )][string  link]
      #|6|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][regexp /[)]/][punctuation .][function test][punctuation (][variable s][punctuation ))] [attribute y][operator =][number 1][punctuation )][string  link]
      #|7|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][variable a] [operator /] [number 2][punctuation )] [attribute y][operator =][number 1][punctuation )][string  link]
      #|8|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][variable of][operator /][number 2][punctuation )] [attribute y][operator =][number 1][punctuation )][string  link]
      #|9|[tag a][punctuation (][attribute x][operator =][punctuation [][regexp /\)/][punctuation .][function test][punctuation (][variable s][punctuation )]] [attribute y][operator =][number 1][punctuation )][string  link]
      #|10|[tag a][punctuation (][attribute x][operator =][punctuation [][regexp /[)]/][punctuation .][function test][punctuation (][variable s][punctuation )]] [attribute y][operator =][number 1][punctuation )][string  link]
      #|11|[tag a][punctuation (][attribute x][operator =][punctuation [][variable a] [operator /] [number 2][punctuation ]] [attribute y][operator =][number 1][punctuation )][string  link]
      #|12|[tag a][punctuation (][attribute x][operator =][punctuation [][variable of][operator /][number 2][punctuation ]] [attribute y][operator =][number 1][punctuation )][string  link]
      #|13|[tag p][string  after]
      #|
    ),
  )
}

///|
test "comments and keywords in an attribute value" {
  // Each line after the attributes is Pug again.
  inspect(
    show(
      (
        #|a(x=f(/* base */ "/") title="ok") link
        #|p after
        #|a(x=() => { if (ok) f(); else /'/.test(s) } y=1) link
        #|p after
        #|a(x=1 /* a ) b */ y=2) link
        #|p after
      ),
    ),
    content=(
      #|1|[tag a][punctuation (][attribute x][operator =][function f][punctuation (][comment /* base */] [string "/"][punctuation )] [attribute title][operator =][string "ok"][punctuation )][string  link]
      #|2|[tag p][string  after]
      #|3|[tag a][punctuation (][attribute x][operator =][punctuation ()] [operator =>] [punctuation {] [keyword if] [punctuation (][variable ok][punctuation )] [function f][punctuation ();] [keyword else] [regexp /'/][punctuation .][function test][punctuation (][variable s][punctuation )] [punctuation }] [attribute y][operator =][number 1][punctuation )][string  link]
      #|4|[tag p][string  after]
      #|5|[tag a][punctuation (][attribute x][operator =][number 1] [comment /* a ) b */] [attribute y][operator =][number 2][punctuation )][string  link]
      #|6|[tag p][string  after]
      #|
    ),
  )
}
