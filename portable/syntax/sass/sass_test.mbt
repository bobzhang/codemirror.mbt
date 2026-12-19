///|
fn show(source : String) -> String {
  @syntax.render(source, @sass.mode().tokenizer().tokenize(source)[:])
}

///|
test "an indented Sass stylesheet" {
  inspect(
    show(
      (
        #|// Sass (indented) sample
        #|@use "sass:math"
        #|$primary: #3c4fe0
        #|=center($w: 100%)
        #|  display: flex
        #|  width: $w
        #|.card
        #|  +center(50%)
        #|  color: darken($primary, 10%)
        #|  &:hover
        #|    color: rgba(0, 0, 0, .5)
        #|  /* block comment
        #|     continues here
        #|  font: bold #{math.div(16px, 2)}/1.5 "Helvetica #{$x}", sans-serif
        #|  @if $primary == blue
        #|    border: 1px solid !important
        #|  @else
        #|    border: none
        #|a[href^="http"], ul > li::before, %placeholder
        #|  background: url(img.png) no-repeat -2px
        #|  @extend .card
        #|@include breakpoint(md)
      ),
    ),
    content=(
      #|1|[comment // Sass (indented) sample]
      #|2|[keyword @use] [string "sass:math"]
      #|3|[variable+declaration $primary][punctuation :] [variable+builtin+readonly #3c4fe0]
      #|4|[keyword =][function+declaration center][punctuation (][variable $w][punctuation :] [number 100%][punctuation )]
      #|5|  [property display][punctuation :] [variable+builtin+readonly flex]
      #|6|  [property width][punctuation :] [variable $w]
      #|7|[meta .card]
      #|8|  [keyword +][function center][punctuation (][number 50%][punctuation )]
      #|9|  [property color][punctuation :] [function darken][punctuation (][variable $primary][punctuation ,] [number 10%][punctuation )]
      #|10|  [variable+builtin+readonly &][type :hover]
      #|11|    [property color][punctuation :] [function rgba][punctuation (][number 0][punctuation ,] [number 0][punctuation ,] [number 0][punctuation ,] [number .5][punctuation )]
      #|12|  [comment /* block comment]
      #|13|     [comment continues here]
      #|14|  [property font][punctuation :] [variable+builtin+readonly bold] [punctuation #{][variable math][punctuation .][function div][punctuation (][number 16px][punctuation ,] [number 2][punctuation )}][operator /][number 1.5] [string "Helvetica ][punctuation #{][variable $x][punctuation }][string "][punctuation ,] [variable+builtin+readonly sans-serif]
      #|15|  [keyword @if] [variable $primary] [operator ==] [variable+builtin+readonly blue]
      #|16|    [property border][punctuation :] [number 1px] [variable+builtin+readonly solid] [keyword !important]
      #|17|  [keyword @else]
      #|18|    [property border][punctuation :] [variable+builtin+readonly none]
      #|19|[tag a][punctuation [][attribute href][operator ^=][string "http"][punctuation ],] [tag ul] [operator >] [tag li][type ::before][punctuation ,] [meta %placeholder]
      #|20|  [property background][punctuation :] [function url][punctuation (][string img.png][punctuation )] [variable+builtin+readonly no-repeat] [number -2px]
      #|21|  [keyword @extend] [meta .card]
      #|22|[keyword @include] [function breakpoint][punctuation (][variable+builtin+readonly md][punctuation )]
      #|
    ),
  )
}
