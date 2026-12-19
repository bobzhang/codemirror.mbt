///|
fn show(source : String) -> String {
  @syntax.render(source, @r.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|# comment
        #|#' A roxygen comment.
        #|x <- c(1, 2.5e3, 0x1F, .5, 10L, 2i)
        #|f <- function(a, b = 2) {
        #|  if (a > b) a else b
        #|}
        #|y %in% z; `odd name` -> w
        #|s <- "esc \x41 \u{1F} str
        #|on two lines"
        #|for (i in 1:10)
        #|  print(i)
        #|list(a = TRUE, b = NA) |> stats::setNames(nm = x$name)
        #|r <- r"(raw \n "string")" ; sq <- \(x) x^2
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[comment+doc #' A roxygen comment.]
      #|3|[variable+declaration x] [operator <-] [function+builtin c][punctuation (][number 1][punctuation ,] [number 2.5e3][punctuation ,] [number 0x1F][punctuation ,] [number .5][punctuation ,] [number 10L][punctuation ,] [number 2i][punctuation )]
      #|4|[function+declaration f] [operator <-] [keyword function][punctuation (][variable+declaration a][punctuation ,] [variable+declaration b] [operator =] [number 2][punctuation )] [punctuation {]
      #|5|  [keyword if] [punctuation (][variable a] [operator >] [variable b][punctuation )] [variable a] [keyword else] [variable b]
      #|6|[punctuation }]
      #|7|[variable y] [operator %in%] [variable z][punctuation ;] [variable `odd name`] [operator ->] [variable w]
      #|8|[variable+declaration s] [operator <-] [string "esc ][escape \x41][string  ][escape \u{1F}][string  str]
      #|9|[string on two lines"]
      #|10|[keyword for] [punctuation (][variable i] [keyword in] [number 1][operator :][number 10][punctuation )]
      #|11|  [function+builtin print][punctuation (][variable i][punctuation )]
      #|12|[function+builtin list][punctuation (][attribute a] [operator =] [keyword TRUE][punctuation ,] [attribute b] [operator =] [keyword NA][punctuation )] [operator |>] [meta stats::][function+builtin setNames][punctuation (][attribute nm] [operator =] [variable x][operator $][property name][punctuation )]
      #|13|[variable+declaration r] [operator <-] [string r"(raw \n "string")"] [punctuation ;] [function+declaration sq] [operator <-] [keyword \][punctuation (][variable+declaration x][punctuation )] [variable x][operator ^][number 2]
      #|
    ),
  )
}

///|
test "a named argument may be a function" {
  assert_true(
    show("lapply(xs, FUN = function(x) x)").contains("[attribute FUN]"),
  )
  assert_true(show("f(g = \\(x) x)").contains("[attribute g]"))
  // Assigning a function with `<-` inside parentheses is not an argument.
  assert_true(show("f <- function(x) x").contains("[function+declaration f]"))
}

///|
test "raw strings with dashes" {
  let shown = show("r <- r\"--(a )\" )-\"\nb)--\" x")
  assert_true(shown.contains("2|[string b)--\"] [variable x]"))
}
