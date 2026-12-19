///|
fn show(source : String, dialect~ : @css.Dialect = Css) -> String {
  let tokenizer = @css.mode(dialect~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "css" {
  inspect(
    show(
      (
        #|@media screen and (min-width: 768px) {
        #|  a:hover, div.note > p::first-line { color: #f00 !important; }
        #|}
        #|.box { -webkit-box-shadow: 0 0 2px rgba(0, 0, 0, .5); background: url(img.png) }
        #|/* a
        #|   comment */ [data-x="y"] { --gap: 1.5em; margin: calc(var(--gap) * -2) }
      ),
    ),
    content=(
      #|1|[keyword @media] [variable+builtin+readonly screen] [keyword and] [punctuation (][property min-width][punctuation :] [number 768px][punctuation )] [punctuation {]
      #|2|  [tag a][punctuation :][type hover][punctuation ,] [tag div][meta .note] [operator >] [tag p][punctuation ::][type first-line] [punctuation {] [property color][punctuation :] [variable+builtin+readonly #f00] [keyword !important][punctuation ;] [punctuation }]
      #|3|[punctuation }]
      #|4|[meta .box] [punctuation {] [meta -webkit-][property box-shadow][punctuation :] [number 0] [number 0] [number 2px] [function rgba][punctuation (][number 0][punctuation ,] [number 0][punctuation ,] [number 0][punctuation ,] [number .5][punctuation );] [property background][punctuation :] [function url][punctuation (][string img.png][punctuation )] [punctuation }]
      #|5|[comment /* a]
      #|6|[comment    comment */] [punctuation [][attribute data-x][operator =][string "y"][punctuation ]] [punctuation {] [variable+declaration --gap][punctuation :] [number 1.5em][punctuation ;] [property margin][punctuation :] [function calc][punctuation (][function var][punctuation (][variable --gap][punctuation )] [operator *] [number -2][punctuation )] [punctuation }]
      #|
    ),
  )
}

///|
test "scss" {
  inspect(
    show(
      (
        #|$size: 12px !default;
        #|@mixin pad($w: 2px) { padding: $w; }
        #|.card { &:hover { color: darken($c, 10%); } &__x { margin: #{$size}/2; } }
        #|%base { @extend %other; @include pad(1px); }
        #|@each $k in $map { .x-#{$k} { width: math.div(1, 2); } } // done
      ),
      dialect=Scss,
    ),
    content=(
      #|1|[variable+declaration $size][punctuation :] [number 12px] [keyword !default][punctuation ;]
      #|2|[keyword @mixin] [function+declaration pad][punctuation (][variable $w][punctuation :] [number 2px][punctuation )] [punctuation {] [property padding][punctuation :] [variable $w][punctuation ;] [punctuation }]
      #|3|[meta .card] [punctuation {] [variable+builtin+readonly &][punctuation :][type hover] [punctuation {] [property color][punctuation :] [function darken][punctuation (][variable $c][punctuation ,] [number 10%][punctuation );] [punctuation }] [variable+builtin+readonly &][tag __x] [punctuation {] [property margin][punctuation :] [punctuation #{][variable $size][punctuation }][operator /][number 2][punctuation ;] [punctuation }] [punctuation }]
      #|4|[meta %base] [punctuation {] [keyword @extend] [meta %other][punctuation ;] [keyword @include] [function pad][punctuation (][number 1px][punctuation );] [punctuation }]
      #|5|[keyword @each] [variable $k] [keyword in] [variable $map] [punctuation {] [meta .x-][punctuation #{][variable $k][punctuation }] [punctuation {] [property width][punctuation :] [function math.div][punctuation (][number 1][punctuation ,] [number 2][punctuation );] [punctuation }] [punctuation }] [comment // done]
      #|
    ),
  )
}

///|
test "less" {
  inspect(
    show(
      (
        #|@color: #333;
        #|.mixin(@a; @b: 2px) when (iscolor(@a)) { color: @a; }
        #|.box { .mixin(@color); width: ~"calc(100% - @{w})"; &:extend(.base all); }
        #|@detached: { background: red; };
        #|@media (min-width: 768px) { @detached(); } // done
      ),
      dialect=Less,
    ),
    content=(
      #|1|[variable+declaration @color][punctuation :] [variable+builtin+readonly #333][punctuation ;]
      #|2|[meta .mixin][punctuation (][variable @a][punctuation ;] [variable @b][punctuation :] [number 2px][punctuation )] [keyword when] [punctuation (][function iscolor][punctuation (][variable @a][punctuation ))] [punctuation {] [property color][punctuation :] [variable @a][punctuation ;] [punctuation }]
      #|3|[meta .box] [punctuation {] [meta .mixin][punctuation (][variable @color][punctuation );] [property width][punctuation :] [operator ~][string "calc(100% - @{w})"][punctuation ;] [variable+builtin+readonly &][punctuation :][function extend][punctuation (][meta .base] [tag all][punctuation );] [punctuation }]
      #|4|[variable+declaration @detached][punctuation :] [punctuation {] [property background][punctuation :] [variable+builtin+readonly red][punctuation ;] [punctuation };]
      #|5|[keyword @media] [punctuation (][property min-width][punctuation :] [number 768px][punctuation )] [punctuation {] [function @detached][punctuation ();] [punctuation }] [comment // done]
      #|
    ),
  )
}

///|
test "multi-line comments and keyframes" {
  inspect(
    show(
      (
        #|@keyframes spin {
        #|  from { transform: rotate(0deg) }
        #|  to { transform: rotate(360deg) } /* end
        #|  of */ }
      ),
    ),
    content=(
      #|1|[keyword @keyframes] [variable+declaration spin] [punctuation {]
      #|2|  [tag from] [punctuation {] [property transform][punctuation :] [function rotate][punctuation (][number 0deg][punctuation )] [punctuation }]
      #|3|  [tag to] [punctuation {] [property transform][punctuation :] [function rotate][punctuation (][number 360deg][punctuation )] [punctuation }] [comment /* end]
      #|4|[comment   of */] [punctuation }]
      #|
    ),
  )
}

///|
test "review: a comment opened by /*/" {
  inspect(
    show("/*/ comment */ a { color: red; }\n/*/\ncolor: red;\n*/ b {}"),
    content=(
      #|1|[comment /*/ comment */] [tag a] [punctuation {] [property color][punctuation :] [variable+builtin+readonly red][punctuation ;] [punctuation }]
      #|2|[comment /*/]
      #|3|[comment color: red;]
      #|4|[comment */] [tag b] [punctuation {}]
      #|
    ),
  )
}

///|
test "review: values continued after a comma" {
  inspect(
    show(
      (
        #|.card {
        #|  box-shadow: 0 1px 2px #000,
        #|    0 2px 4px #111;
        #|  font-family: "Helvetica", // note
        #|    sans-serif;
        #|  a:hover, /* x */
        #|  b { color: red }
        #|}
      ),
      dialect=Scss,
    ),
    content=(
      #|1|[meta .card] [punctuation {]
      #|2|  [property box-shadow][punctuation :] [number 0] [number 1px] [number 2px] [variable+builtin+readonly #000][punctuation ,]
      #|3|    [number 0] [number 2px] [number 4px] [variable+builtin+readonly #111][punctuation ;]
      #|4|  [property font-family][punctuation :] [string "Helvetica"][punctuation ,] [comment // note]
      #|5|    [variable+builtin+readonly sans-serif][punctuation ;]
      #|6|  [tag a][punctuation :][type hover][punctuation ,] [comment /* x */]
      #|7|  [tag b] [punctuation {] [property color][punctuation :] [variable+builtin+readonly red] [punctuation }]
      #|8|[punctuation }]
      #|
    ),
  )
}
