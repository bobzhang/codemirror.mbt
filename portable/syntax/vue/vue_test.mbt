///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "typescript" => Some(@javascript.mode(dialect=TypeScript).tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "scss" => Some(@css.mode(dialect=Scss).tokenizer())
    "coffeescript" => Some(@coffeescript.mode().tokenizer())
    "stylus" => Some(@stylus.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String) -> String {
  let tokenizer = @vue.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "component" {
  inspect(
    show(
      (
        #|<template>
        #|  <p :class="{ a: b }">{{ message | upper }} and {{ other }}{{</p>
        #|  {{ x }}{{y}}
        #|</template>
        #|<template lang="pug">
        #|div#app
        #|</template>
        #|<script lang="coffee">
        #|x = (a) -> a * 2
        #|</script>
        #|<script lang="ts">
        #|let x: number = 1
        #|</script>
        #|<style lang="stylus">
        #|.app
        #|  color red
        #|</style>
        #|<style lang="scss" scoped>
        #|$c: #fff;
        #|</style>
      ),
    ),
    content=(
      #|1|[punctuation <][tag template][punctuation >]
      #|2|  [punctuation <][tag p] [attribute :class][operator =][string "{ a: b }"][punctuation >][meta {{ message | upper }}] and [meta {{ other }}]{{[punctuation </][tag p][punctuation >]
      #|3|  [meta {{ x }}{{y}}]
      #|4|[punctuation </][tag template][punctuation >]
      #|5|[punctuation <][tag template] [attribute lang][operator =][string "pug"][punctuation >]
      #|6|div#app
      #|7|[punctuation </][tag template][punctuation >]
      #|8|[punctuation <][tag script] [attribute lang][operator =][string "coffee"][punctuation >]
      #|9|[function+declaration x] [operator =] [punctuation (][variable a][punctuation )] [operator ->] [variable a] [operator *] [number 2]
      #|10|[punctuation </][tag script][punctuation >]
      #|11|[punctuation <][tag script] [attribute lang][operator =][string "ts"][punctuation >]
      #|12|[keyword let] [variable+declaration x][punctuation :] [type+builtin number] [operator =] [number 1]
      #|13|[punctuation </][tag script][punctuation >]
      #|14|[punctuation <][tag style] [attribute lang][operator =][string "stylus"][punctuation >]
      #|15|[meta .app]
      #|16|  [property color] [variable+builtin+readonly red]
      #|17|[punctuation </][tag style][punctuation >]
      #|18|[punctuation <][tag style] [attribute lang][operator =][string "scss"] [attribute scoped][punctuation >]
      #|19|[variable+declaration $c][punctuation :] [variable+builtin+readonly #fff][punctuation ;]
      #|20|[punctuation </][tag style][punctuation >]
      #|
    ),
  )
}

///|
test "language" {
  debug_inspect(
    [
      @vue.language("script", " type=\"text/x-coffee\""),
      @vue.language("script", " type=\"text/ecmascript-6\""),
      @vue.language("script", " type=\"text/ecmascript-\""),
      @vue.language("style", " type=\"text/x-styl\""),
      @vue.language("style", " type=\"text/sass-x\""),
      @vue.language("style", " type=\"less\""),
      @vue.language("style", " lang=\"SCSS\""),
      @vue.language("template", " lang=\"vue-template\""),
      @vue.language("template", " type=\"text/x-handlebars-template\""),
      @vue.language("template", ""),
      @vue.language("div", ""),
    ],
    content=(
      #|[
      #|  Some("coffeescript"),
      #|  Some("javascript"),
      #|  None,
      #|  Some("stylus"),
      #|  Some("sass"),
      #|  Some("less"),
      #|  Some("scss"),
      #|  Some("vue"),
      #|  Some("handlebars"),
      #|  Some("vue-template"),
      #|  None,
      #|]
    ),
  )
}

///|
test "an unquoted lang or type chooses the language" {
  // CodeMirror's regular expression makes the quotes optional.
  inspect(
    show(
      (
        #|<script lang=coffee>x = -> 1</script>
        #|<style lang=scss>$c: #fff;</style>
      ),
    ),
    content=(
      #|1|[punctuation <][tag script] [attribute lang][operator =][string coffee][punctuation >][function+declaration x] [operator =] [operator ->] [number 1][punctuation </][tag script][punctuation >]
      #|2|[punctuation <][tag style] [attribute lang][operator =][string scss][punctuation >][variable+declaration $c][punctuation :] [variable+builtin+readonly #fff][punctuation ;</][tag style][punctuation >]
      #|
    ),
  )
}

///|
test "embedded content reads ahead only within its element" {
  // Stylus reads the next line to tell a selector from a declaration; it
  // sees nothing past the end tag, and the next line only up to it.
  inspect(
    show(
      (
        #|<style lang="stylus">
        #|ul li</style>
        #|  <p>indented html</p>
        #|<style lang="stylus">
        #|ul li
        #|  color red</style>
      ),
    ),
    content=(
      #|1|[punctuation <][tag style] [attribute lang][operator =][string "stylus"][punctuation >]
      #|2|[property ul] [variable+builtin+readonly li][punctuation </][tag style][punctuation >]
      #|3|  [punctuation <][tag p][punctuation >]indented html[punctuation </][tag p][punctuation >]
      #|4|[punctuation <][tag style] [attribute lang][operator =][string "stylus"][punctuation >]
      #|5|[tag ul] [tag li]
      #|6|  [property color] [variable+builtin+readonly red][punctuation </][tag style][punctuation >]
      #|
    ),
  )
}

///|
test "interpolations lie over HTML that sees the whole line" {
  inspect(
    show(
      (
        #|<template><p attr=foo{{x}}bar>text</p></template>
        #|<template><script>var b = 1; // comment {{ y }} still</script></template>
        #|<template><p title="a {{ b }} c">d {{ e }} f {{ g</p></template>
      ),
    ),
    content=(
      #|1|[punctuation <][tag template][punctuation ><][tag p] [attribute attr][operator =][string foo][meta {{x}}][string bar][punctuation >]text[punctuation </][tag p][punctuation ></][tag template][punctuation >]
      #|2|[punctuation <][tag template][punctuation ><][tag script][punctuation >][keyword var] [variable+declaration b] [operator =] [number 1][punctuation ;] [comment // comment ][meta {{ y }}][comment  still][punctuation </][tag script][punctuation ></][tag template][punctuation >]
      #|3|[punctuation <][tag template][punctuation ><][tag p] [attribute title][operator =][string "a ][meta {{ b }}][string  c"][punctuation >]d [meta {{ e }}] f {{ g[punctuation </][tag p][punctuation ></][tag template][punctuation >]
      #|
    ),
  )
}

///|
test "an interpolation hides the HTML's tokens under it" {
  inspect(
    show("<template>{{ a</script>b }}c</template>"),
    content=(
      #|1|[punctuation <][tag template][punctuation >][meta {{ a</script>b }}]c[punctuation </][tag template][punctuation >]
      #|
    ),
  )
}

///|
test "a line of many braces without a closing pair is read once" {
  // With no `}}` after a `{{`, none follows a later one either, so the
  // search stops there instead of starting again at every brace.
  let source = "<template>{{ a }}" + "{".repeat(50000) + "</template>"
  let tokenizer = @vue.mode(resolve~).tokenizer()
  let tokens = tokenizer.tokenize(source)[0]
  inspect(tokens.length(), content="7")
}
