///|
fn show(source : String) -> String {
  @syntax.render(source, @livescript.mode().tokenizer().tokenize(source)[:])
}

///|
test "a LiveScript sample" {
  inspect(
    show(
      (
        #|# comment
        #|/* doc
        #| comment */
        #|require! fs
        #|add = (x, y) -> x + y
        #|class Foo extends Bar
        #|  constructor: (@name) ->
        #|    super ...
        #|  greet: ->
        #|    "Hello #{@name} and #name"
        #|list = [1 to 10] |> map (* 2) |> filter even
        #|obj = {a: 1, b: 'two', c: yes, d: void}
        #|if x is not y then z else w
        #|for own k, v of obj
        #|  console.log k, v
        #|words = <[ foo bar baz ]>
        #|re = /ab+c/gi
        #|here = //
        #|  ab # comment
        #|  c //g
        #|s = '''
        #|  doc string
        #|'''
        #|t = """multi
        #|  line"""
        #|n = 0xFF + 16rFF + 1_000.5e3
        #|js = `alert(1)`
        #|x = \word
        #|Math.max it
        #|is-array = (xs) -> xs instanceof Array
        #|try
        #|  throw new Error
        #|catch e
        #|  e.message?.length
        #|let
        #|  a = 1
        #|package private
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[comment /* doc]
      #|3|[comment  comment */]
      #|4|[function require][keyword !] [variable fs]
      #|5|[function+declaration add] [operator =] [punctuation (][variable x][punctuation ,] [variable y][punctuation )] [operator ->] [variable x] [operator +] [variable y]
      #|6|[keyword class] [type+declaration Foo] [keyword extends] [type Bar]
      #|7|  [function+declaration constructor][punctuation :] [punctuation (][property @name][punctuation )] [operator ->]
      #|8|    [keyword super] [operator ...]
      #|9|  [function+declaration greet][punctuation :] [operator ->]
      #|10|    [string "Hello ][punctuation #{][property @name][punctuation }][string  and ][punctuation #][variable name][string "]
      #|11|[variable list] [operator =] [punctuation [][number 1] [operator to] [number 10][punctuation ]] [operator |>] [function map] [punctuation (][operator *] [number 2][punctuation )] [operator |>] [function filter] [variable even]
      #|12|[variable obj] [operator =] [punctuation {][property a][punctuation :] [number 1][punctuation ,] [property b][punctuation :] [string 'two'][punctuation ,] [property c][punctuation :] [variable+builtin+readonly yes][punctuation ,] [property d][punctuation :] [variable+builtin+readonly void][punctuation }]
      #|13|[keyword if] [variable x] [operator is] [operator not] [variable y] [keyword then] [variable z] [keyword else] [variable w]
      #|14|[keyword for] [keyword own] [variable k][punctuation ,] [variable v] [keyword of] [variable obj]
      #|15|  [variable console][punctuation .][function log] [variable k][punctuation ,] [variable v]
      #|16|[variable words] [operator =] [string <[ foo bar baz ]>]
      #|17|[variable re] [operator =] [regexp /ab+c/gi]
      #|18|[variable here] [operator =] [regexp //]
      #|19|[regexp   ab ][comment # comment]
      #|20|[regexp   c //g]
      #|21|[variable s] [operator =] [string ''']
      #|22|[string   doc string]
      #|23|[string ''']
      #|24|[variable t] [operator =] [string """multi]
      #|25|[string   line"""]
      #|26|[variable n] [operator =] [number 0xFF] [operator +] [number 16rFF] [operator +] [number 1_000.5e3]
      #|27|[variable js] [operator =] [string `alert(1)`]
      #|28|[variable x] [operator =] [string \word]
      #|29|[type+builtin Math][punctuation .][function max] [variable+builtin it]
      #|30|[function+declaration is-array] [operator =] [punctuation (][variable xs][punctuation )] [operator ->] [variable xs] [operator instanceof] [type+builtin Array]
      #|31|[keyword try]
      #|32|  [keyword throw] [keyword new] [type+builtin Error]
      #|33|[keyword catch] [variable e]
      #|34|  [variable e][punctuation .][property message][operator ?.][property length]
      #|35|[keyword let]
      #|36|  [variable a] [operator =] [number 1]
      #|37|[invalid package] [invalid private]
      #|
    ),
  )
}
