///|
fn show(source : String) -> String {
  @syntax.render(source, @groovy.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|// comment
        #|package com.example.app
        #|import static java.lang.Math.*
        #|@Grab('x')
        #|@groovy.transform.CompileStatic
        #|class Foo extends Bar implements Baz {
        #|  def x = 1.5
        #|  String s = "hello ${name.toUpperCase()} $obj.prop \u0041\n"
        #|  def r = /regex\/\d+/
        #|  def q = a / b / 2
        #|  List<String> names = ['a', "b"]
        #|  Map<String, List<Integer>> m = [key: 1, (k): 2]
        #|  static final int MAX = 0xFF + 10L + 1.5e3d
        #|  def f(a) {
        #|    list.each { it ->
        #|      println it?.name ?: this.@field
        #|    }
        #|    def (p, q) = [1, 2]
        #|    names*.size().findAll { s -> s =~ ~/a+/ }
        #|    return a instanceof String ? null : true
        #|  }
        #|  int[] counts = new int[3]
        #|  /* block */
        #|}
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[keyword package] [variable com][punctuation .][variable example][punctuation .][variable app]
      #|3|[keyword import] [keyword static] [variable java][punctuation .][variable lang][punctuation .][type Math][punctuation .][operator *]
      #|4|[meta @Grab][punctuation (][string 'x'][punctuation )]
      #|5|[meta @groovy.transform.CompileStatic]
      #|6|[keyword class] [type+declaration Foo] [keyword extends] [type Bar] [keyword implements] [type Baz] [punctuation {]
      #|7|  [keyword def] [variable+declaration x] [operator =] [number 1.5]
      #|8|  [type+builtin String] [variable+declaration s] [operator =] [string "hello ][escape ${][variable name][punctuation .][function toUpperCase][punctuation ()][escape }][string  ][escape $][variable obj][punctuation .][property prop][string  ][escape \u0041\n][string "]
      #|9|  [keyword def] [variable+declaration r] [operator =] [regexp /regex][escape \/\d][regexp +/]
      #|10|  [keyword def] [variable+declaration q] [operator =] [variable a] [operator /] [variable b] [operator /] [number 2]
      #|11|  [type+builtin List][punctuation <][type+builtin String][punctuation >] [variable+declaration names] [operator =] [punctuation [][string 'a'][punctuation ,] [string "b"][punctuation ]]
      #|12|  [type+builtin Map][punctuation <][type+builtin String][punctuation ,] [type+builtin List][punctuation <][type+builtin Integer][punctuation >>] [variable+declaration m] [operator =] [punctuation [][property key][punctuation :] [number 1][punctuation ,] [punctuation (][variable k][punctuation ):] [number 2][punctuation ]]
      #|13|  [keyword static] [keyword final] [type+builtin int] [variable+declaration MAX] [operator =] [number 0xFF] [operator +] [number 10L] [operator +] [number 1.5e3d]
      #|14|  [keyword def] [function+declaration f][punctuation (][variable a][punctuation )] [punctuation {]
      #|15|    [variable list][punctuation .][function each] [punctuation {] [variable it] [operator ->]
      #|16|      [function+builtin println] [variable it][operator ?.][property name] [operator ?:] [variable+builtin this][operator .@][property field]
      #|17|    [punctuation }]
      #|18|    [keyword def] [punctuation (][variable p][punctuation ,] [variable q][punctuation )] [operator =] [punctuation [][number 1][punctuation ,] [number 2][punctuation ]]
      #|19|    [variable names][operator *.][function size][punctuation ().][function findAll] [punctuation {] [variable s] [operator ->] [variable s] [operator =~] [operator ~][regexp /a+/] [punctuation }]
      #|20|    [keyword return] [variable a] [keyword instanceof] [type+builtin String] [operator ?] [keyword null] [punctuation :] [keyword true]
      #|21|  [punctuation }]
      #|22|  [type+builtin int][punctuation []] [variable+declaration counts] [operator =] [keyword new] [type+builtin int][punctuation [][number 3][punctuation ]]
      #|23|  [comment /* block */]
      #|24|[punctuation }]
      #|
    ),
  )
}

///|
test "multi-line strings and comments" {
  inspect(
    show(
      (
        #|/**
        #| * Doc comment.
        #| */
        #|def t = '''triple
        #|  quoted \t'''
        #|def g = """multi ${ items.collect {
        #|  "<$it>" } } line
        #|  $x.y"""
        #|def ds = $/dollar $name
        #|  slashy $$ $/ /$
        #|def sl = /multi
        #|line/
        #|def broken = "never closed
        #|def after = 1 /* open
        #| still */ + 2
      ),
    ),
    content=(
      #|1|[comment+doc /**]
      #|2|[comment+doc  * Doc comment.]
      #|3|[comment+doc  */]
      #|4|[keyword def] [variable+declaration t] [operator =] [string '''triple]
      #|5|[string   quoted ][escape \t][string ''']
      #|6|[keyword def] [variable+declaration g] [operator =] [string """multi ][escape ${] [variable items][punctuation .][function collect] [punctuation {]
      #|7|  [string "<][escape $][variable it][string >"] [punctuation }] [escape }][string  line]
      #|8|[string   ][escape $][variable x][punctuation .][property y][string """]
      #|9|[keyword def] [variable+declaration ds] [operator =] [string $/dollar ][escape $][variable name]
      #|10|[string   slashy ][escape $$][string  ][escape $/][string  /$]
      #|11|[keyword def] [variable+declaration sl] [operator =] [regexp /multi]
      #|12|[regexp line/]
      #|13|[keyword def] [variable+declaration broken] [operator =] [string "never closed]
      #|14|[keyword def] [variable+declaration after] [operator =] [number 1] [comment /* open]
      #|15|[comment  still */] [operator +] [number 2]
      #|
    ),
  )
}
