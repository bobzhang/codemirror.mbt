///|
fn show(source : String) -> String {
  @syntax.render(source, @crystal.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|# comment
        #|require "http/server"
        #|module Foo
        #|  abstract def bar
        #|  class Baz < Qux(Int32)
        #|    @[JSON::Field(key: "x")]
        #|    property x : String?
        #|    @@count = 0_i64
        #|    def initialize(@x = nil)
        #|      if x.nil? && !y
        #|        puts "hi #{@x} {{ macro }} done"
        #|      elsif x == :sym || x === :"quoted"
        #|        a = [1, 2.5e3, 0x1F, 0o17, 0b101]
        #|      else
        #|        h = {"a" => 'c', 'b' => '\n'}
        #|      end
        #|      %w(a b c) + %r{re#{1}} + %q<raw> + %(paren)
        #|      x %= 3
        #|      %var
        #|    end
        #|    def +(other) end
        #|    def []=(i, v); end
        #|    def self.create(name : String) : self; end
        #|    def value=(@value); end
        #|  end
        #|  macro m(name)
        #|    {% for x in [1] %}
        #|      def {{name.id}}; end
        #|    {% end %}
        #|  end
        #|  lib C
        #|    fun puts(s : UInt8*) : Int32
        #|  end
        #|  x = y ? a : b
        #|  case z
        #|  when 1 then 2
        #|  end
        #|  r = /a\/b#{x}/i if s =~ /^\d+$/
        #|  q = a / b / c
        #|  xs.map(&.name).select { |n| n.size > 2 }
        #|end
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[keyword require] [string "http/server"]
      #|3|[keyword module] [type+declaration Foo]
      #|4|  [keyword abstract] [keyword def] [function+declaration bar]
      #|5|  [keyword class] [type+declaration Baz] [operator <] [type Qux][punctuation (][type+builtin Int32][punctuation )]
      #|6|    [meta @[JSON::Field][punctuation (][property key][punctuation :] [string "x"][punctuation )][meta ]]
      #|7|    [function+builtin property] [variable x] [punctuation :] [type+builtin String][operator ?]
      #|8|    [variable @@count] [operator =] [number 0_i64]
      #|9|    [keyword def] [function+declaration initialize][punctuation (][variable @x] [operator =] [keyword nil][punctuation )]
      #|10|      [keyword if] [variable x][punctuation .][property nil?] [operator &&] [operator !][variable y]
      #|11|        [function+builtin puts] [string "hi ][escape #{][variable @x][escape }][string  ][meta {{] [keyword macro] [meta }}][string  done"]
      #|12|      [keyword elsif] [variable x] [operator ==] [variable+builtin+readonly :sym] [operator ||] [variable x] [operator ===] [variable+builtin+readonly :"quoted"]
      #|13|        [variable a] [operator =] [punctuation [][number 1][punctuation ,] [number 2.5e3][punctuation ,] [number 0x1F][punctuation ,] [number 0o17][punctuation ,] [number 0b101][punctuation ]]
      #|14|      [keyword else]
      #|15|        [variable h] [operator =] [punctuation {][string "a"] [operator =>] [string 'c'][punctuation ,] [string 'b'] [operator =>] [string '][escape \n][string '][punctuation }]
      #|16|      [keyword end]
      #|17|      [string %w(a b c)] [operator +] [regexp %r{re][escape #{][number 1][escape }][regexp }] [operator +] [string %q<raw>] [operator +] [string %(paren)]
      #|18|      [variable x] [operator %=] [number 3]
      #|19|      [meta %var]
      #|20|    [keyword end]
      #|21|    [keyword def] [function+declaration +][punctuation (][variable other][punctuation )] [keyword end]
      #|22|    [keyword def] [function+declaration []=][punctuation (][variable i][punctuation ,] [variable v][punctuation );] [keyword end]
      #|23|    [keyword def] [variable+builtin self][punctuation .][function+declaration create][punctuation (][variable name] [punctuation :] [type+builtin String][punctuation )] [punctuation :] [variable+builtin self][punctuation ;] [keyword end]
      #|24|    [keyword def] [function+declaration value=][punctuation (][variable @value][punctuation );] [keyword end]
      #|25|  [keyword end]
      #|26|  [keyword macro] [function+declaration m][punctuation (][variable name][punctuation )]
      #|27|    [meta {%] [keyword for] [variable x] [keyword in] [punctuation [][number 1][punctuation ]] [meta %}]
      #|28|      [keyword def] [meta {{][variable name][punctuation .][property id][meta }}][punctuation ;] [keyword end]
      #|29|    [meta {%] [keyword end] [meta %}]
      #|30|  [keyword end]
      #|31|  [keyword lib] [type+declaration C]
      #|32|    [keyword fun] [function+declaration puts][punctuation (][variable s] [punctuation :] [type+builtin UInt8][operator *][punctuation )] [punctuation :] [type+builtin Int32]
      #|33|  [keyword end]
      #|34|  [variable x] [operator =] [variable y] [operator ?] [variable a] [punctuation :] [variable b]
      #|35|  [keyword case] [variable z]
      #|36|  [keyword when] [number 1] [keyword then] [number 2]
      #|37|  [keyword end]
      #|38|  [variable r] [operator =] [regexp /a][escape \/][regexp b][escape #{][variable x][escape }][regexp /i] [keyword if] [variable s] [operator =~] [regexp /^][escape \d][regexp +$/]
      #|39|  [variable q] [operator =] [variable a] [operator /] [variable b] [operator /] [variable c]
      #|40|  [variable xs][punctuation .][function map][punctuation (][operator &][punctuation .][property name][punctuation ).][property select] [punctuation {] [operator |][variable n][operator |] [variable n][punctuation .][property size] [operator >] [number 2] [punctuation }]
      #|41|[keyword end]
      #|
    ),
  )
}

///|
test "heredocs" {
  inspect(
    show(
      (
        #|s = <<-EOS
        #|  heredoc #{interp} "quotes"
        #|  EOS
        #|t = <<-'RAW'
        #|  raw #{no}
        #|RAW
        #|foo(<<-A, <<-B)
        #|  a
        #|  A
        #|  b
        #|  B
        #|done
      ),
    ),
    content=(
      #|1|[variable s] [operator =] [string <<-EOS]
      #|2|[string   heredoc ][escape #{][variable interp][escape }][string  "quotes"]
      #|3|  [string EOS]
      #|4|[variable t] [operator =] [string <<-'RAW']
      #|5|[string   raw #{no}]
      #|6|[string RAW]
      #|7|[function foo][punctuation (][string <<-A][punctuation ,] [string <<-B][punctuation )]
      #|8|[string   a]
      #|9|  [string A]
      #|10|[string   b]
      #|11|  [string B]
      #|12|[variable done]
      #|
    ),
  )
}

///|
test "multi-line strings and interpolation" {
  inspect(
    show(
      (
        #|s = "one
        #|two #{ items.map { |i|
        #|  "<#{i}>" } } three
        #|four"
        #|w = %w(a (b)
        #|  c) + %Q[x [y]
        #|  z]
        #|{% if flag?(:linux) %}
        #|  x = {{ @type.name.stringify }}
        #|{% end %}
      ),
    ),
    content=(
      #|1|[variable s] [operator =] [string "one]
      #|2|[string two ][escape #{] [variable items][punctuation .][property map] [punctuation {] [operator |][variable i][operator |]
      #|3|  [string "<][escape #{][variable i][escape }][string >"] [punctuation }] [escape }][string  three]
      #|4|[string four"]
      #|5|[variable w] [operator =] [string %w(a (b)]
      #|6|[string   c)] [operator +] [string %Q[x [y]]
      #|7|[string   z]]
      #|8|[meta {%] [keyword if] [function flag?][punctuation (][variable+builtin+readonly :linux][punctuation )] [meta %}]
      #|9|  [variable x] [operator =] [meta {{] [variable @type][punctuation .][property name][punctuation .][property stringify] [meta }}]
      #|10|[meta {%] [keyword end] [meta %}]
      #|
    ),
  )
}

///|
test "review: a ] closing an earlier line's array is punctuation" {
  inspect(
    show(
      (
        #|a = [
        #|  1
        #|]
      ),
    ),
    content=(
      #|1|[variable a] [operator =] [punctuation []
      #|2|  [number 1]
      #|3|[punctuation ]]
      #|
    ),
  )
}
