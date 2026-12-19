///|
fn show(source : String) -> String {
  @syntax.render(source, @scheme.tokenizer.tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|; comment
        #|#| block #| nested |#
        #| comment |#
        #|(define (square x)
        #|  (* x x))
        #|(define-syntax swap! (syntax-rules () ((_ a b) (let ((t a)) (set! a b) (set! b t)))))
        #|(let ((a 1.5e3) (b #x1F) (c #t) (d #\space) (e -1/2))
        #|  (display "str\"ing
        #|continued" |sym bol|)
        #|  '(quoted list (nested)) 'atom `(a ,b ,@c)
        #|  #;(commented
        #|     out) (car lst)
        #|  (lambda (y) (+ y 1)) #(1 2) add1 abc)
      ),
    ),
    content=(
      #|1|[comment ; comment]
      #|2|[comment #| block #| nested |#]
      #|3|[comment  comment |#]
      #|4|[punctuation (][keyword define] [punctuation (][function+declaration square] [variable+declaration x][punctuation )]
      #|5|  [punctuation (][function+builtin *] [variable x] [variable x][punctuation ))]
      #|6|[punctuation (][keyword define-syntax] [function+declaration swap!] [punctuation (][keyword syntax-rules] [punctuation ()] [punctuation ((][function _] [variable a] [variable b][punctuation )] [punctuation (][keyword let] [punctuation ((][variable+declaration t] [variable a][punctuation ))] [punctuation (][keyword set!] [variable a] [variable b][punctuation )] [punctuation (][keyword set!] [variable b] [variable t][punctuation )))))]
      #|7|[punctuation (][keyword let] [punctuation ((][variable+declaration a] [number 1.5e3][punctuation )] [punctuation (][variable+declaration b] [number #x1F][punctuation )] [punctuation (][variable+declaration c] [keyword #t][punctuation )] [punctuation (][variable+declaration d] [string #\space][punctuation )] [punctuation (][variable+declaration e] [number -1/2][punctuation ))]
      #|8|  [punctuation (][function+builtin display] [string "str][escape \"][string ing]
      #|9|[string continued"] [variable |sym bol|][punctuation )]
      #|10|  [meta '][punctuation (][variable+readonly quoted] [variable+readonly list] [punctuation (][variable+readonly nested][punctuation ))] [meta '][variable+readonly atom] [meta `][punctuation (][function a] [meta ,][variable b] [meta ,@][variable c][punctuation )]
      #|11|  [comment #;(commented]
      #|12|[comment      out)] [punctuation (][function+builtin car] [variable lst][punctuation )]
      #|13|  [punctuation (][keyword lambda] [punctuation (][variable+declaration y][punctuation )] [punctuation (][function+builtin +] [variable y] [number 1][punctuation ))] [meta #][punctuation (][number 1] [number 2][punctuation )] [variable add1] [variable abc][punctuation )]
      #|
    ),
  )
}
