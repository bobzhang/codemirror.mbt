///|
fn show(source : String) -> String {
  @syntax.render(source, @commonlisp.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|; comment
        #|(defun square (x &optional (y 2))
        #|  "doc"
        #|  (let ((z (* x x)))
        #|    #| block #| nested |#
        #|    |# (format t "~a" z) #'car (mapcar #'1+ '(1 2)) :key &rest 1.5e3 #x1F |sym|))
        #|(defvar *count* 0)
        #|(defclass point () ((x :initarg :x)))
        #|#+sbcl (sb-ext:quit) #\Space #\a (1+ 2) nil t
      ),
    ),
    content=(
      #|1|[comment ; comment]
      #|2|[punctuation (][keyword defun] [function+declaration square] [punctuation (][variable+declaration x] [keyword &optional] [punctuation (][variable+declaration y] [number 2][punctuation ))]
      #|3|  [string "doc"]
      #|4|  [punctuation (][keyword let] [punctuation ((][variable+declaration z] [punctuation (][function+builtin *] [variable x] [variable x][punctuation )))]
      #|5|    [comment #| block #| nested |#]
      #|6|[comment     |#] [punctuation (][function+builtin format] [keyword t] [string "~a"] [variable z][punctuation )] [meta #'][function+builtin car] [punctuation (][function+builtin mapcar] [meta #'][function+builtin 1+] [meta '][punctuation (][number 1] [number 2][punctuation ))] [variable+readonly :key] [keyword &rest] [number 1.5e3] [number #x1F] [variable |sym|][punctuation ))]
      #|7|[punctuation (][keyword defvar] [variable+declaration *count*] [number 0][punctuation )]
      #|8|[punctuation (][keyword defclass] [type+declaration point] [punctuation ()] [punctuation ((][function x] [variable+readonly :initarg] [variable+readonly :x][punctuation )))]
      #|9|[meta #+sbcl] [punctuation (][function sb-ext:quit][punctuation )] [string #\Space] [string #\a] [punctuation (][function+builtin 1+] [number 2][punctuation )] [keyword nil] [keyword t]
      #|
    ),
  )
}
