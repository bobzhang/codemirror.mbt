///|
fn show(source : String) -> String {
  @syntax.render(source, @smalltalk.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|Object subclass: #Foo
        #|  instanceVariableNames: 'a b'
        #|  category: 'it''s'
        #|"a comment
        #|  over two lines"
        #|at: index put: value
        #|  | t u |
        #|  t := index + 16r1F + 2.5e3.
        #|  ^[:y | y * 2] value: $a; yourself.
        #|  #(1 2 #sym #'quoted' #+) size printString
        #|isEmpty
        #|  ^self size = 0 and: [nil isNil]
      ),
    ),
    content=(
      #|1|[type Object] [function subclass][punctuation :] [string #Foo]
      #|2|  [function instanceVariableNames][punctuation :] [string 'a b']
      #|3|  [function category][punctuation :] [string 'it''s']
      #|4|[comment "a comment]
      #|5|[comment   over two lines"]
      #|6|[function+declaration at][punctuation :] [variable+declaration index] [function+declaration put][punctuation :] [variable+declaration value]
      #|7|  [operator |] [variable+declaration t] [variable+declaration u] [operator |]
      #|8|  [variable t] [operator :=] [variable index] [operator +] [number 16r1F] [operator +] [number 2.5e3][punctuation .]
      #|9|  [operator ^][punctuation [][operator :][variable+declaration y] [operator |] [variable y] [operator *] [number 2][punctuation ]] [function value][punctuation :] [string $a][punctuation ;] [function yourself][punctuation .]
      #|10|  [meta #][punctuation (][number 1] [number 2] [string #sym] [string #'quoted'] [string #+][punctuation )] [function size] [function printString]
      #|11|[function+declaration isEmpty]
      #|12|  [operator ^][variable+builtin self] [function size] [operator =] [number 0] [function and][punctuation :] [punctuation [][keyword nil] [function isNil][punctuation ]]
      #|
    ),
  )
}

///|
test "temporaries continue on the next line" {
  let out = show(
    (
      #|foo
      #|  | alpha beta
      #|    gamma delta |
      #|  alpha := 1
    ),
  )
  assert_true(
    out.contains(
      "3|    [variable+declaration gamma] [variable+declaration delta] [operator |]",
    ),
  )
  assert_true(out.contains("4|  [variable alpha]"))
}
