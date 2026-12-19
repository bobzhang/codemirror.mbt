///|
fn show(source : String) -> String {
  @syntax.render(source, @coffeescript.mode().tokenizer().tokenize(source)[:])
}

///|
test "classes, strings, regular expressions and calls" {
  inspect(
    show(
      (
        #|# comment
        #|### block
        #|comment ###
        #|class Foo extends Bar
        #|  constructor: (@x, y = 1.5) ->
        #|    @z = [1, 0x1F, 2e3]
        #|    if x is on and not y
        #|      return "str #{x + "in"} \n"
        #|  method: =>
        #|    s = '''triple
        #|    quoted'''
        #|    r = /regex/g
        #|    a = b / c
        #|    obj = {a: 1, b: 2}
        #|    obj.prop?.call()
        #|    console.log a, "multi
        #|line"
        #|    re = ///
        #|      ^ \d+ # digits
        #|      #{name}
        #|    ///i
        #|    throw new Error "x"
        #|add = (a, b) -> a + b
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[comment ### block]
      #|3|[comment comment ###]
      #|4|[keyword class] [type+declaration Foo] [keyword extends] [type Bar]
      #|5|  [function+declaration constructor][punctuation :] [punctuation (][property @x][punctuation ,] [variable y] [operator =] [number 1.5][punctuation )] [operator ->]
      #|6|    [property @z] [operator =] [punctuation [][number 1][punctuation ,] [number 0x1F][punctuation ,] [number 2e3][punctuation ]]
      #|7|    [keyword if] [variable x] [operator is] [variable+builtin+readonly on] [operator and] [operator not] [variable y]
      #|8|      [keyword return] [string "str ][punctuation #{][variable x] [operator +] [string "in"][punctuation }][string  ][escape \n][string "]
      #|9|  [function+declaration method][punctuation :] [operator =>]
      #|10|    [variable s] [operator =] [string '''triple]
      #|11|[string     quoted''']
      #|12|    [variable r] [operator =] [regexp /regex/g]
      #|13|    [variable a] [operator =] [variable b] [operator /] [variable c]
      #|14|    [variable obj] [operator =] [punctuation {][property a][punctuation :] [number 1][punctuation ,] [property b][punctuation :] [number 2][punctuation }]
      #|15|    [variable obj][punctuation .][property prop][operator ?.][function call][punctuation ()]
      #|16|    [variable console][punctuation .][function log] [variable a][punctuation ,] [string "multi]
      #|17|[string line"]
      #|18|    [variable re] [operator =] [regexp ///]
      #|19|[regexp       ^ \d+ ][comment # digits]
      #|20|[regexp       ][punctuation #{][variable name][punctuation }]
      #|21|[regexp     ///i]
      #|22|    [keyword throw] [keyword new] [type+builtin Error] [string "x"]
      #|23|[function+declaration add] [operator =] [punctuation (][variable a][punctuation ,] [variable b][punctuation )] [operator ->] [variable a] [operator +] [variable b]
      #|
    ),
  )
}
