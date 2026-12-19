///|
fn show(source : String) -> String {
  @syntax.render(
    source,
    @haskell_literate.mode().tokenizer().tokenize(source)[:],
  )
}

///|
test "bird tracks and code blocks" {
  inspect(
    show(
      (
        #|Some prose.
        #|> main = print 42
        #|More prose.
        #|> f x = x + 1 {- open
        #|still prose
        #|> -} where
        #|\begin{code}
        #|g :: Int -> Int
        #|\end{code}
      ),
    ),
    content=(
      #|1|[comment Some prose.]
      #|2|[meta >] [variable+declaration main] [operator =] [function+builtin print] [number 42]
      #|3|[comment More prose.]
      #|4|[meta >] [variable+declaration f] [variable x] [operator =] [variable x] [operator +] [number 1] [comment {- open]
      #|5|[comment still prose]
      #|6|[meta >] [comment -}] [keyword where]
      #|7|[meta \begin{code}]
      #|8|[variable+declaration g] [operator ::] [type+builtin Int] [operator ->] [type+builtin Int]
      #|9|[meta \end{code}]
      #|
    ),
  )
}
