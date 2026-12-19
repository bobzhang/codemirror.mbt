///|
fn show(source : String) -> String {
  @syntax.render(source, @mumps.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|LABEL ; comment
        #| set x=1,y="str""q" w !,x
        #| i x>0 d sub^ROU q:x=1
        #| s ^G(1)=$P(x,",",2) @ind
        #| . w $$func(1.5e2),$io
        #|add(a,b) q a+b
        #|bad "open
        #| f i=1:1:10 w i  q
      ),
    ),
    content=(
      #|1|[function+declaration LABEL] [comment ; comment]
      #|2| [keyword set] [variable x][operator =][number 1][punctuation ,][variable y][operator =][string "str][escape ""][string q"] [keyword w] [operator !][punctuation ,][variable x]
      #|3| [keyword i] [variable x][operator >][number 0] [keyword d] [variable sub][operator ^][variable ROU] [keyword q][punctuation :][variable x][operator =][number 1]
      #|4| [keyword s] [operator ^][variable G][punctuation (][number 1][punctuation )][operator =][function+builtin $P][punctuation (][variable x][punctuation ,][string ","][punctuation ,][number 2][punctuation )] [operator @][variable ind]
      #|5| [punctuation .] [keyword w] [function $$func][punctuation (][number 1.5e2][punctuation ),][variable+builtin $io]
      #|6|[function+declaration add][punctuation (][variable+declaration a][punctuation ,][variable+declaration b][punctuation )] [keyword q] [variable a][operator +][variable b]
      #|7|[function+declaration bad] [string "open]
      #|8| [keyword f] [variable i][operator =][number 1][punctuation :][number 1][punctuation :][number 10] [keyword w] [variable i]  [keyword q]
      #|
    ),
  )
}
