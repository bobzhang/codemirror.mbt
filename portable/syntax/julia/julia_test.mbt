///|
fn show(source : String) -> String {
  @syntax.render(source, @julia.tokenizer.tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|# comment
        #|#= block #= nested =#
        #|   still =#
        #|function f(x::Int64, y)
        #|  a = [1, 2.5e3, 0x1F, 3im, .5]
        #|  s = "str $x and $(a[1] + 1)\n" * """triple
        #|  "quoted" $(y)"""
        #|  c = 'c'; d = '\u0041'; r = r"^\d+$"
        #|  for i in 1:10
        #|    @show a[end] :sym x' Base.println(x.field)
        #|  end
        #|  return x' ? 1 : 2
        #|end
        #|mutable struct Foo{T} <: Bar end
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[comment #= block #= nested =#]
      #|3|[comment    still =#]
      #|4|[keyword function] [function+declaration f][punctuation (][variable x][operator ::][type+builtin Int64][punctuation ,] [variable y][punctuation )]
      #|5|  [variable a] [operator =] [punctuation [][number 1][punctuation ,] [number 2.5e3][punctuation ,] [number 0x1F][punctuation ,] [number 3im][punctuation ,] [number .5][punctuation ]]
      #|6|  [variable s] [operator =] [string "str ][escape $][variable x][string  and ][escape $(][variable a][punctuation [][number 1][punctuation ]] [operator +] [number 1][escape )\n][string "] [operator *] [string """triple]
      #|7|[string   "quoted" ][escape $(][variable y][escape )][string """]
      #|8|  [variable c] [operator =] [string 'c'][punctuation ;] [variable d] [operator =] [string '][escape \u0041][string '][punctuation ;] [variable r] [operator =] [meta r][regexp "^\d+$"]
      #|9|  [keyword for] [variable i] [operator in] [number 1][operator :][number 10]
      #|10|    [meta @show] [variable a][punctuation [][keyword end][punctuation ]] [variable+readonly :sym] [variable x][operator '] [meta Base.][function println][punctuation (][variable x][punctuation .][property field][punctuation )]
      #|11|  [keyword end]
      #|12|  [keyword return] [variable x][operator '] [operator ?] [number 1] [operator :] [number 2]
      #|13|[keyword end]
      #|14|[keyword mutable] [keyword struct] [type+declaration Foo][punctuation {][type T][punctuation }] [operator <:] [type Bar] [keyword end]
      #|
    ),
  )
}
