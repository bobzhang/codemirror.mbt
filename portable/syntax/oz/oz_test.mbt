///|
fn show(source : String) -> String {
  @syntax.render(source, @oz.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|% comment
        #|local X Y in
        #|  X = 1.5 Y = ~3 P = point(x:1 y:~2.0e~1)
        #|  proc {Foo A} {Browse A.x} end
        #|  F = fun {$ X} X * 2 end
        #|  class Bar from BaseObject
        #|    attr count:0
        #|    meth init skip end
        #|    meth 'quoted'(X) count := @count + X end
        #|  end
        #|  /* block
        #|  comment */ "str\"ing" 'atom' [] `Escaped Var`
        #|end
      ),
    ),
    content=(
      #|1|[comment % comment]
      #|2|[keyword local] [variable X] [variable Y] [keyword in]
      #|3|  [variable X] [operator =] [number 1.5] [variable Y] [operator =] [number ~3] [variable P] [operator =] [variable+readonly point][punctuation (][property x][operator :][number 1] [property y][operator :][number ~2.0e~1][punctuation )]
      #|4|  [keyword proc] [punctuation {][function+declaration Foo] [variable A][punctuation }] [punctuation {][function Browse] [variable A][operator .][property x][punctuation }] [keyword end]
      #|5|  [variable F] [operator =] [keyword fun] [punctuation {][operator $] [variable X][punctuation }] [variable X] [operator *] [number 2] [keyword end]
      #|6|  [keyword class] [type+declaration Bar] [keyword from] [variable BaseObject]
      #|7|    [keyword attr] [property count][operator :][number 0]
      #|8|    [keyword meth] [function+declaration init] [keyword skip] [keyword end]
      #|9|    [keyword meth] [function+declaration 'quoted'][punctuation (][variable X][punctuation )] [variable+readonly count] [operator :=] [operator @][variable+readonly count] [operator +] [variable X] [keyword end]
      #|10|  [keyword end]
      #|11|  [comment /* block]
      #|12|[comment   comment */] [string "str][escape \"][string ing"] [variable+readonly 'atom'] [keyword []] [variable `Escaped Var`]
      #|13|[keyword end]
      #|
    ),
  )
}
