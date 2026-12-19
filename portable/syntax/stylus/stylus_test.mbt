///|
fn show(source : String) -> String {
  @syntax.render(source, @stylus.mode().tokenizer().tokenize(source)[:])
}

///|
test "a Stylus stylesheet" {
  inspect(
    show(
      (
        #|// comment
        #|@import 'foo'
        #|/* block
        #|   comment */
        #|$color = #fff
        #|$map = { a: 1, b: 2 }
        #|body
        #|  font 14px/1.5 Helvetica, sans-serif
        #|  color $color !important
        #|  background url(img.png)
        #|  &:hover
        #|    color red
        #|  &__elem
        #|    margin 0 auto
        #|  .item, #main > a
        #|    padding: 10px 2em
        #|    -webkit-border-radius 3px
        #|  a.b
        #|    width calc(100% - 10px)
        #|@media screen and (max-width: 600px)
        #|  div
        #|    display none
        #|@keyframes spin
        #|  0%
        #|    opacity 0
        #|  100%
        #|    opacity 1
        #|mixin(args...)
        #|  if args is defined
        #|    border args
        #|  else
        #|    return null
        #|+block-mix()
        #|  color: blue
        #|.foo
        #|  @extend .bar
        #|  {$prop} 1px
        #|  a = b if c
        #|  i = 0
        #|  mixin(1px) // a call
        #|table
        #|  border-collapse collapse
        #|input[type=text]
        #|  color: rgba(0, 0, 0, .5)
        #|@font-face
        #|  font-family Foo
        #|  src url("foo.woff")
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[keyword @import] [string 'foo']
      #|3|[comment /* block]
      #|4|[comment    comment */]
      #|5|[variable+declaration $color] [operator =] [variable+builtin+readonly #fff]
      #|6|[variable+declaration $map] [operator =] [punctuation {] [property a][punctuation :] [number 1][punctuation ,] [property b][punctuation :] [number 2] [punctuation }]
      #|7|[tag body]
      #|8|  [property font] [number 14px][operator /][number 1.5] [variable+builtin+readonly Helvetica][punctuation ,] [variable+builtin+readonly sans-serif]
      #|9|  [property color] [variable $color] [keyword !important]
      #|10|  [property background] [function url][punctuation (][string img.png][punctuation )]
      #|11|  [variable+builtin+readonly &][type :hover]
      #|12|    [property color] [variable+builtin+readonly red]
      #|13|  [variable+builtin+readonly &][meta __elem]
      #|14|    [property margin] [number 0] [variable+builtin+readonly auto]
      #|15|  [meta .item][punctuation ,] [meta #main] [operator >] [tag a]
      #|16|    [property padding][punctuation :] [number 10px] [number 2em]
      #|17|    [property -webkit-border-radius] [number 3px]
      #|18|  [tag a][meta .b]
      #|19|    [property width] [function calc][punctuation (][number 100%] [operator -] [number 10px][punctuation )]
      #|20|[keyword @media] [variable+builtin+readonly screen] [operator and] [punctuation (][property max-width][punctuation :] [number 600px][punctuation )]
      #|21|  [tag div]
      #|22|    [property display] [variable+builtin+readonly none]
      #|23|[keyword @keyframes] [variable+declaration spin]
      #|24|  [number 0%]
      #|25|    [property opacity] [number 0]
      #|26|  [number 100%]
      #|27|    [property opacity] [number 1]
      #|28|[function+declaration mixin][punctuation (][variable args][operator ...][punctuation )]
      #|29|  [keyword if] [variable+builtin+readonly args] [operator is] [operator defined]
      #|30|    [property border] [variable+builtin+readonly args]
      #|31|  [keyword else]
      #|32|    [keyword return] [variable+builtin+readonly null]
      #|33|[keyword +][function block-mix][punctuation ()]
      #|34|  [property color][punctuation :] [variable+builtin+readonly blue]
      #|35|[meta .foo]
      #|36|  [keyword @extend] [meta .bar]
      #|37|  [punctuation {][variable $prop][punctuation }] [number 1px]
      #|38|  [variable+declaration a] [operator =] [variable+builtin+readonly b] [keyword if] [variable+builtin+readonly c]
      #|39|  [variable+declaration i] [operator =] [number 0]
      #|40|  [function mixin][punctuation (][number 1px][punctuation )] [comment // a call]
      #|41|[tag table]
      #|42|  [property border-collapse] [variable+builtin+readonly collapse]
      #|43|[tag input][punctuation [][attribute type][operator =][string text][punctuation ]]
      #|44|  [property color][punctuation :] [function rgba][punctuation (][number 0][punctuation ,] [number 0][punctuation ,] [number 0][punctuation ,] [number .5][punctuation )]
      #|45|[keyword @font-face]
      #|46|  [property font-family] [variable+builtin+readonly Foo]
      #|47|  [property src] [function url][punctuation (][string "foo.woff"][punctuation )]
      #|
    ),
  )
}
