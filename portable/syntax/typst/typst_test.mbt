///|
fn show(source : String) -> String {
  @syntax.render(source, @typst.mode().tokenizer().tokenize(source)[:])
}

///|
test "markup" {
  inspect(
    show(
      (
        #|= Intro to _Typst_ <intro>
        #|Some *strong and _both_* text, snake_case, 2\*3 and 中*文*字。
        #|- item with `raw` and `` empty
        #|  + nested -- dash...
        #|12. numbered~item \
        #|/ Term: its description: here
        #|See @intro, @fig:one[p. 7]. Mail \@me \u{1f600}.
        #|(see https://typst.app/docs(a).) // comment
        #|a /* one /* two */
        #|three */ b *left open
        #|across lines* and *to the
        #|
        #|paragraph's end - [x] ] =
        #|=no heading
        #|- + = Heading <label> after
      ),
    ),
    content=(
      #|1|[heading = Intro to ][emphasis _Typst_][heading  ][link <intro>]
      #|2|Some [strong *strong and _both_*] text, snake_case, 2[escape \*]3 and 中[strong *文*]字。
      #|3|[punctuation -] item with [string `raw`] and [string ``] empty
      #|4|  [punctuation +] nested [escape --] dash[escape ...]
      #|5|[punctuation 12.] numbered[escape ~]item [escape \]
      #|6|[punctuation /][strong  Term][punctuation :] its description: here
      #|7|See [link @intro], [link @fig:one][punctuation []p. 7[punctuation ]]. Mail [escape \@]me [escape \u{1f600}].
      #|8|(see [link https://typst.app/docs(a)].) [comment // comment]
      #|9|a [comment /* one /* two */]
      #|10|[comment three */] b [strong *left open]
      #|11|[strong across lines*] and [strong *to the]
      #|12|
      #|13|paragraph's end - [x] ] =
      #|14|=no heading
      #|15|[punctuation -] [punctuation +] [heading = Heading ][link <label>] after
      #|
    ),
  )
}

///|
test "code after a hash ends where its expression does" {
  inspect(
    show(
      (
        #|#name.first, #f(1).at(0)[a *b*][c]. (x) #sym.arrow.r; next
        #|#let x = 1 + 2pt; text #let f(a, b: 50%) = a * b
        #|#set text(font: "New \"C\" \u{41}", size: 1.5em) if x == none
        #|#show heading.where(level: 1): it => [#it.body]
        #|#import "@preview/cetz:0.3.2": canvas, draw as d
        #|#if x.len() > 0 [yes *b*] else if not y { no } else [maybe] text (1)
        #|#for (k, v) in pairs(d) [#k: #v] and more
        #|#while x < 5 { x += 1 } text
        #|#context text.lang is text, #context { counter(page).get() } too
        #|#(1, 2).sum() #{1 + 2} #"str".len() #[content] #none. #break x
        #|# alone, #, C# and #1.5 and #"a".
        #|#show "a" : [b]
        #|#return 1.max(2)
        #|价格 #price，#f(1)。
      ),
    ),
    content=(
      #|1|[variable #name][punctuation .][property first], [function #f][punctuation (][number 1][punctuation ).][function at][punctuation (][number 0][punctuation )[]a [strong *b*][punctuation ][]c[punctuation ]]. (x) [variable #sym][punctuation .][property arrow][punctuation .][property r][punctuation ;] next
      #|2|[keyword #let] [variable+declaration x] [operator =] [number 1] [operator +] [number 2pt][punctuation ;] text [keyword #let] [function+declaration f][punctuation (][variable a][punctuation ,] [attribute b][punctuation :] [number 50%][punctuation )] [operator =] [variable a] [operator *] [variable b]
      #|3|[keyword #set] [function text][punctuation (][attribute font][punctuation :] [string "New ][escape \"][string C][escape \"][string  ][escape \u{41}][string "][punctuation ,] [attribute size][punctuation :] [number 1.5em][punctuation )] [keyword if] [variable x] [operator ==] [variable+builtin+readonly none]
      #|4|[keyword #show] [variable heading][punctuation .][function where][punctuation (][attribute level][punctuation :] [number 1][punctuation ):] [variable it] [operator =>] [punctuation [][variable #it][punctuation .][property body][punctuation ]]
      #|5|[keyword #import] [string "@preview/cetz:0.3.2"][punctuation :] [variable canvas][punctuation ,] [variable draw] [keyword as] [variable+declaration d]
      #|6|[keyword #if] [variable x][punctuation .][function len][punctuation ()] [operator >] [number 0] [punctuation []yes [strong *b*][punctuation ]] [keyword else] [keyword if] [keyword not] [variable y] [punctuation {] [variable no] [punctuation }] [keyword else] [punctuation []maybe[punctuation ]] text (1)
      #|7|[keyword #for] [punctuation (][variable+declaration k][punctuation ,] [variable+declaration v][punctuation )] [keyword in] [function pairs][punctuation (][variable d][punctuation )] [punctuation [][variable #k]: [variable #v][punctuation ]] and more
      #|8|[keyword #while] [variable x] [operator <] [number 5] [punctuation {] [variable x] [operator +=] [number 1] [punctuation }] text
      #|9|[keyword #context] [variable text][punctuation .][property lang] is text, [keyword #context] [punctuation {] [function counter][punctuation (][variable page][punctuation ).][function get][punctuation ()] [punctuation }] too
      #|10|[punctuation #(][number 1][punctuation ,] [number 2][punctuation ).][function sum][punctuation ()] [punctuation #{][number 1] [operator +] [number 2][punctuation }] [string #"str"][punctuation .][function len][punctuation ()] [punctuation #[]content[punctuation ]] [variable+builtin+readonly #none]. [keyword #break] x
      #|11|# alone, #, C# and [number #1.5] and [string #"a"].
      #|12|[keyword #show] [string "a"] [punctuation :] [punctuation []b[punctuation ]]
      #|13|[keyword #return] [number 1][punctuation .][function max][punctuation (][number 2][punctuation )]
      #|14|价格 [variable #price]，[function #f][punctuation (][number 1][punctuation )]。
      #|
    ),
  )
}

///|
test "code over several lines" {
  inspect(
    show(
      (
        #|#let template(title: none, doc) = {
        #|  // set up
        #|  set page(margin: (x: 1cm, "y": 0x1f))
        #|  let (a, b: c, ..rest) = (1, <label>)
        #|  if a <= b [
        #|    = Heading #a
        #|    - see [1] here
        #|  ] else { a.map(x => -x)
        #|    .filter(i => i != .5e3) }
        #|  "multi
        #|  line"
        #|  import "a.typ": *
        #|}
        #|#if a {
        #|} else {
        #|  b
        #|} text
        #|#text(
        #|  red,
        #|)[*a*] is red
      ),
    ),
    content=(
      #|1|[keyword #let] [function+declaration template][punctuation (][attribute title][punctuation :] [variable+builtin+readonly none][punctuation ,] [variable doc][punctuation )] [operator =] [punctuation {]
      #|2|  [comment // set up]
      #|3|  [keyword set] [function page][punctuation (][attribute margin][punctuation :] [punctuation (][property x][punctuation :] [number 1cm][punctuation ,] [string "y"][punctuation :] [number 0x1f][punctuation ))]
      #|4|  [keyword let] [punctuation (][variable+declaration a][punctuation ,] [property b][punctuation :] [variable+declaration c][punctuation ,] [operator ..][variable+declaration rest][punctuation )] [operator =] [punctuation (][number 1][punctuation ,] [link <label>][punctuation )]
      #|5|  [keyword if] [variable a] [operator <=] [variable b] [punctuation []
      #|6|    [heading = Heading ][variable #a]
      #|7|    [punctuation -] see [1] here
      #|8|  [punctuation ]] [keyword else] [punctuation {] [variable a][punctuation .][function map][punctuation (][variable x] [operator =>] [operator -][variable x][punctuation )]
      #|9|    [punctuation .][function filter][punctuation (][variable i] [operator =>] [variable i] [operator !=] [number .5e3][punctuation )] [punctuation }]
      #|10|  [string "multi]
      #|11|[string   line"]
      #|12|  [keyword import] [string "a.typ"][punctuation :] [operator *]
      #|13|[punctuation }]
      #|14|[keyword #if] [variable a] [punctuation {]
      #|15|[punctuation }] [keyword else] [punctuation {]
      #|16|  [variable b]
      #|17|[punctuation }] text
      #|18|[function #text][punctuation (]
      #|19|  [variable red][punctuation ,]
      #|20|[punctuation )[][strong *a*][punctuation ]] is red
      #|
    ),
  )
}

///|
test "math" {
  inspect(
    show(
      (
        #|$x^2 + frac(alpha, 2.5) "if" a_1 \ &= sum_(i=0)^n arrow.r.long$ text
        #|$ [0, 1) -> #x.y vec(1) $ and #f($a$, 1)
        #|$ a
        #|  #let y = 1; b // c
        #|$ done
        #|#let s = $x$ + 1
      ),
    ),
    content=(
      #|1|[keyword $][variable x][operator ^][number 2] [operator +] [function frac]([variable alpha], [number 2.5]) [string "if"] [variable a][operator _][number 1] [escape \] [operator &=] [variable sum][operator _]([variable i][operator =][number 0])[operator ^][variable n] [variable arrow.r.long][keyword $] text
      #|2|[keyword $] [[number 0], [number 1]) [operator ->] [variable #x][punctuation .][property y] [function vec]([number 1]) [keyword $] and [function #f][punctuation (][keyword $][variable a][keyword $][punctuation ,] [number 1][punctuation )]
      #|3|[keyword $] [variable a]
      #|4|  [keyword #let] [variable+declaration y] [operator =] [number 1][punctuation ;] [variable b] [comment // c]
      #|5|[keyword $] done
      #|6|[keyword #let] [variable+declaration s] [operator =] [keyword $][variable x][keyword $] [operator +] [number 1]
      #|
    ),
  )
}

///|
test "code ends with the math around it" {
  inspect(
    [
      "$#set text(blue)$ a *b*", "$#let x = 1$ a", "$#if a$ b", "$#let s = $x$ + 1; y$ a",
      "$#show \"a\": $b$$ c", "$#import \"a.typ\": *$ a *b*", "$#let x = 1 /*\n*/$ a *b*",
    ]
    .map(show)
    .join(""),
    content=(
      #|1|[keyword $#set] [function text][punctuation (][variable blue][punctuation )][keyword $] a [strong *b*]
      #|1|[keyword $#let] [variable+declaration x] [operator =] [number 1][keyword $] a
      #|1|[keyword $#if] [variable a][keyword $] b
      #|1|[keyword $#let] [variable+declaration s] [operator =] [keyword $][variable x][keyword $] [operator +] [number 1][punctuation ;] [variable y][keyword $] a
      #|1|[keyword $#show] [string "a"][punctuation :] [keyword $][variable b][keyword $$] c
      #|1|[keyword $#import] [string "a.typ"][punctuation :] [operator *][keyword $] a [strong *b*]
      #|1|[keyword $#let] [variable+declaration x] [operator =] [number 1] [comment /*]
      #|2|[comment */][keyword $] a [strong *b*]
      #|
    ),
  )
}

///|
test "only a conditional takes an else" {
  inspect(
    [
      "#for x in y [#x] else *a*", "#while x { } else a", "#if x [a] else [b] else c",
      "#if x [a] else if y [b] else [c] else d", "#context if x [a] else [b] else c",
      "= C# and # *#*",
    ]
    .map(show)
    .join(""),
    content=(
      #|1|[keyword #for] [variable+declaration x] [keyword in] [variable y] [punctuation [][variable #x][punctuation ]] else [strong *a*]
      #|1|[keyword #while] [variable x] [punctuation {] [punctuation }] else a
      #|1|[keyword #if] [variable x] [punctuation []a[punctuation ]] [keyword else] [punctuation []b[punctuation ]] else c
      #|1|[keyword #if] [variable x] [punctuation []a[punctuation ]] [keyword else] [keyword if] [variable y] [punctuation []b[punctuation ]] [keyword else] [punctuation []c[punctuation ]] else d
      #|1|[keyword #context] [keyword if] [variable x] [punctuation []a[punctuation ]] [keyword else] [punctuation []b[punctuation ]] else c
      #|1|[heading = C# and # ][strong *#*]
      #|
    ),
  )
}

///|
test "a block comment over several lines does not end code" {
  inspect(
    show(
      (
        #|#let f(x) = /* compute
        #|
        #|result */ {
        #|  let y = x + 1
        #|}
        #|#if /* check
        #|*/ cond { a } text
        #|#x/* a
        #|*/ text
      ),
    ),
    content=(
      #|1|[keyword #let] [function+declaration f][punctuation (][variable x][punctuation )] [operator =] [comment /* compute]
      #|2|
      #|3|[comment result */] [punctuation {]
      #|4|  [keyword let] [variable+declaration y] [operator =] [variable x] [operator +] [number 1]
      #|5|[punctuation }]
      #|6|[keyword #if] [comment /* check]
      #|7|[comment */] [variable cond] [punctuation {] [variable a] [punctuation }] text
      #|8|[variable #x][comment /* a]
      #|9|[comment */] text
      #|
    ),
  )
}

///|
test "comments and statements between the parts of an expression" {
  inspect(
    show(
      (
        #|#if a /* b
        #|*/ { c } *d*
        #|#if a { b } /* c */ else /* d */ if e { f } /* g
        #|*/ else { h } else *i* // j
        #|#if a { b } /* c */ *d*
        #|#context include "a.typ"
        #|#context /* a */ { b } *c*
      ),
    ),
    content=(
      #|1|[keyword #if] [variable a] [comment /* b]
      #|2|[comment */] [punctuation {] [variable c] [punctuation }] [strong *d*]
      #|3|[keyword #if] [variable a] [punctuation {] [variable b] [punctuation }] [comment /* c */] [keyword else] [comment /* d */] [keyword if] [variable e] [punctuation {] [variable f] [punctuation }] [comment /* g]
      #|4|[comment */] [keyword else] [punctuation {] [variable h] [punctuation }] else [strong *i*] [comment // j]
      #|5|[keyword #if] [variable a] [punctuation {] [variable b] [punctuation }] [comment /* c */] [strong *d*]
      #|6|[keyword #context] [keyword include] [string "a.typ"]
      #|7|[keyword #context] [comment /* a */] [punctuation {] [variable b] [punctuation }] [strong *c*]
      #|
    ),
  )
}

///|
test "raw text embeds the language it names" {
  let tokenizer = @typst.mode(resolve=name => {
    match name {
      "python" => Some(@python.mode().tokenizer())
      "md" => Some(@markdown.mode().tokenizer())
      _ => None
    }
  }).tokenizer()
  let source =
    #|- a
    #|  ```python
    #|  x = """a
    #|  b""" # c
    #|  ```
    #|```python def f(): pass``` and ```nope a
    #|  b``` c
    #|#raw(```md
    #|Title
    #|===
    #|*a*```, block: true)
    #|`one
    #|two` ```
    #|= plain
    #|```
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[punctuation -] a
      #|2|  [meta ```python]
      #|3|  [variable x] [operator =] [string """a]
      #|4|  [string b"""] [comment # c]
      #|5|  [meta ```]
      #|6|[meta ```python] [keyword def] [function+declaration f][punctuation ():] [keyword pass][meta ```] and [meta ```nope][string  a]
      #|7|[string   b][meta ```] c
      #|8|[function #raw][punctuation (][meta ```md]
      #|9|[heading Title]
      #|10|[heading ===]
      #|11|[emphasis *a*][meta ```][punctuation ,] [attribute block][punctuation :] [variable+builtin+readonly true][punctuation )]
      #|12|[string `one]
      #|13|[string two`] [meta ```]
      #|14|[string = plain]
      #|15|[meta ```]
      #|
    ),
  )
}

///|
test "stray and missing closers" {
  inspect(
    [
      "] ) } #) #f(a]", "#text[a #g(b ] c", "#{ (1 } text", "#[a $x] b$ c] d", "#let x = ) + 1",
      "#f(", "\\", "$", "\"#\"", "a@ <b> < c>", "http://", "#x;; #context", "#if",
      "#if a", "#if a [b] else", "@", "`", "#`", "\\u{", "#\"\\",
    ]
    .map(show)
    .join(""),
    content=(
      #|1|] ) } #) [function #f][punctuation (][variable a][punctuation ]]
      #|1|[function #text][punctuation []a [function #g][punctuation (][variable b] [punctuation ]] c
      #|1|[punctuation #{] [punctuation (][number 1] [punctuation }] text
      #|1|[punctuation #[]a [keyword $][variable x]] [variable b][keyword $] c[punctuation ]] d
      #|1|[keyword #let] [variable+declaration x] [operator =] [punctuation )] [operator +] [number 1]
      #|1|[function #f][punctuation (]
      #|1|[escape \]
      #|1|[keyword $]
      #|1|"[string #"]
      #|1|a@ [link <b>] < c>
      #|1|[link http://]
      #|1|[variable #x][punctuation ;]; [keyword #context]
      #|1|[keyword #if]
      #|1|[keyword #if] [variable a]
      #|1|[keyword #if] [variable a] [punctuation []b[punctuation ]] [keyword else]
      #|1|@
      #|1|[string `]
      #|1|[string #`]
      #|1|[escape \u]{
      #|1|[string #"][escape \]
      #|
    ),
  )
}

///|
test "characters outside the Basic Multilingual Plane" {
  inspect(
    show("/* 😀*/ a \\😀 $😀/* b */ x$ #{ 😀// c"),
    content=(
      #|1|[comment /* 😀*/] a [escape \😀] [keyword $]😀[comment /* b */] [variable x][keyword $] [punctuation #{] 😀[comment // c]
      #|
    ),
  )
}

///|
test "folding" {
  let source =
    #|#let f(
    #|  a,
    #|) = {
    #|  $[0, 1)$
    #|}
    #|#f[
    #|  $(0, 1]$ (text
    #|]
    #|/* a
    #|*/
    #|// b
    #|// c
  let folds = @fold.collect(@typst.mode().tokenizer(), source)
  debug_inspect(
    folds.ranges,
    content=(
      #|[
      #|  { kind: Brackets, from: { line: 0, ch: 7 }, to: { line: 2, ch: 0 } },
      #|  { kind: Brackets, from: { line: 2, ch: 5 }, to: { line: 4, ch: 0 } },
      #|  { kind: Brackets, from: { line: 5, ch: 3 }, to: { line: 7, ch: 0 } },
      #|  {
      #|    kind: BlockComment,
      #|    from: { line: 8, ch: 2 },
      #|    to: { line: 9, ch: 0 },
      #|  },
      #|  {
      #|    kind: LineComments,
      #|    from: { line: 10, ch: 4 },
      #|    to: { line: 11, ch: 4 },
      #|  },
      #|]
    ),
  )
}

///|
test "sections fold by heading, inside the content they are in" {
  let source =
    #|= A
    #|a
    #|== B
    #|b
    #|#block[
    #|  = C
    #|  c
    #|  == D
    #|  d
    #|]
    #|b #f[= x] = y
    #|=
    #|e
    #|#g[
    #|= F
    #|f][
    #|= G
    #|g
    #|]
    #|/* = no */
    #|
    #|== H #footnote[
    #|  note
    #|] h
    #|i
    #|== J /* a
    #|*/
    #|j
    #|#block[
    #|  = K
    #|  #table(
    #|    k
    #|  )]
  let folds = @fold.collect(@typst.mode().tokenizer(), source)
  inspect(
    folds.ranges
    .map(r => {
      let kind = if r.kind is Heading { "section" } else { "brackets" }
      "\{kind} \{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch}"
    })
    .join("\n"),
    content=(
      #|section 0:3-10:13
      #|section 2:4-10:13
      #|brackets 4:7-9:0
      #|section 5:5-8:3
      #|section 7:6-8:3
      #|section 11:1-32:4
      #|brackets 13:3-15:1
      #|section 14:3-15:1
      #|brackets 15:3-18:0
      #|section 16:3-17:1
      #|brackets 21:15-23:0
      #|section 23:3-24:1
      #|brackets 25:7-26:0
      #|section 26:2-32:4
      #|brackets 28:7-32:3
      #|section 29:5-32:3
      #|brackets 30:9-32:2
    ),
  )
}

///|
test "sections push out no other fold" {
  let words = [
    "\n", "\n", "\n", "\n= A", "\n== B ", "\n  = C ", "#f[", "#f(", "#{", "]", "]",
    ")", "}", "][", "/*", "*/", "\n// a\n// b", "\n```md\n# D\n", "\n```\n", " a ",
    "😀",
  ]
  let mode = @typst.mode()
  let whole = mode.tokenizer()
  let without = mode
    .with_folding(
      ReadOnlyArray::from_array(
        mode.folding().iter().filter(r => !(r is Headings(..))).collect(),
      ),
    )
    .tokenizer()
  let mut seed = 161803
  fn next() -> Int32 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    seed >> 8
  }
  let mut sections = 0
  for _ in 0..<5000 {
    let buf = StringBuilder()
    for _ in 0..<(next() % 40) {
      buf.write_string(words[next() % words.length()])
    }
    let source = buf.to_string()
    let texts = @syntax.lines(source)
    let folds = @fold.collect(whole, source)
    let found = folds.ranges
    let shown = folds.lines(n => texts[n])
    for r in found {
      if r.kind is Heading {
        sections += 1
        // In whole lines too, unless it hides nothing or starts on the last
        // line that another fold hides.
        if r.to.line > r.from.line + 1 &&
          !shown.iter().any(l => l.start == r.from.line || l.end == r.from.line) {
          fail("section \{r.from.line}-\{r.to.line} is not shown in\n\{source}")
        }
      }
    }
    let others = @fold.collect(without, source)
    for l in others.lines(n => texts[n]) {
      if !shown.iter().any(s => s.start == l.start && s.end == l.end) {
        fail("lost lines \{l.start}-\{l.end} in\n\{source}")
      }
    }
    for r in others.ranges {
      if !found.contains(r) {
        fail(
          "lost \{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch} in\n\{source}",
        )
      }
    }
  }
  assert_true(sections > 1000)
}

///|
test "in whole lines, a section ends with the content it is in" {
  let source =
    #|#block[
    #|  = K
    #|  #table(
    #|    k
    #|  )]
  let texts = @syntax.lines(source)
  inspect(
    @fold.collect(@typst.mode().tokenizer(), source)
    .lines(n => texts[n])
    .map(r => "\{r.start}-\{r.end}")
    .join(" "),
    content="0-3 1-3 2-3",
  )
}
