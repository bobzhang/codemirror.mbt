///|
fn show(source : String) -> String {
  @syntax.render(source, @ruby.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|class Shape::Point < Struct.new(:x, :y)
        #|  MAX = 0x1F
        #|  def self.origin = new(0, 0)
        #|  def ==(other) = x == other.x && y.nil?
        #|  def to_s
        #|    "(#{x}, #{y.round(2)})\n" + %w[a b].join(' ') + 'it\'s'
        #|  end
        #|end
        #|xs.each_with_index { |v, i| puts v / 2 if v =~ /a\/b#{i}/i }
        #|h = { key: :sym, "k" => ?c, :"q#{1}" => $stdout }
        #|text = <<~EOS + %q(nested (parens)
        #|  body #{h[:key]}
        #|EOS
        #|  continued) 
        #|=begin
        #|doc
        #|=end
        #|__END__
        #|data
      ),
    ),
    content=(
      #|1|[keyword class] [type Shape][punctuation ::][type+declaration Point] [operator <] [type Struct][punctuation .][function new][punctuation (][variable+readonly :x][punctuation ,] [variable+readonly :y][punctuation )]
      #|2|  [variable+readonly MAX] [operator =] [number 0x1F]
      #|3|  [keyword def] [variable+builtin self][punctuation .][function+declaration origin] [operator =] [function new][punctuation (][number 0][punctuation ,] [number 0][punctuation )]
      #|4|  [keyword def] [function+declaration ==][punctuation (][variable other][punctuation )] [operator =] [variable x] [operator ==] [variable other][punctuation .][property x] [operator &&] [variable y][punctuation .][property nil?]
      #|5|  [keyword def] [function+declaration to_s]
      #|6|    [string "(][escape #{][variable x][escape }][string , ][escape #{][variable y][punctuation .][function round][punctuation (][number 2][punctuation )][escape }][string )][escape \n][string "] [operator +] [string %w[a b]][punctuation .][function join][punctuation (][string ' '][punctuation )] [operator +] [string 'it][escape \'][string s']
      #|7|  [keyword end]
      #|8|[keyword end]
      #|9|[variable xs][punctuation .][property each_with_index] [punctuation {] [punctuation |][variable+declaration v][punctuation ,] [variable+declaration i][punctuation |] [function+builtin puts] [variable v] [operator /] [number 2] [keyword if] [variable v] [operator =~] [regexp /a\/b][escape #{][variable i][escape }][regexp /i] [punctuation }]
      #|10|[variable h] [operator =] [punctuation {] [variable+readonly key:] [variable+readonly :sym][punctuation ,] [string "k"] [operator =>] [string ?c][punctuation ,] [variable+readonly :"q][escape #{][number 1][escape }][variable+readonly "] [operator =>] [variable $stdout] [punctuation }]
      #|11|[variable text] [operator =] [string <<~EOS] [operator +] [string %q(nested (parens)]
      #|12|[string   body ][escape #{][variable h][punctuation [][variable+readonly :key][punctuation ]][escape }]
      #|13|[string EOS]
      #|14|[string   continued)] 
      #|15|[comment =begin]
      #|16|[comment doc]
      #|17|[comment =end]
      #|18|[comment __END__]
      #|19|[comment data]
      #|
    ),
  )
}
