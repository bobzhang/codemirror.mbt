///|
fn show(source : String) -> String {
  @syntax.render(source, @brainfuck.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|++++[>++<-]>. comment here
        #|# hash
        #|[ loop comment ]
        #|,.<>
      ),
    ),
    content=(
      #|1|[operator ++++][punctuation [][keyword >][operator ++][keyword <][operator -][punctuation ]][keyword >][function+builtin .] [comment comment] [comment here]
      #|2|[comment #] [comment hash]
      #|3|[punctuation [] [comment loop] [comment comment] [punctuation ]]
      #|4|[function+builtin ,.][keyword <>]
      #|
    ),
  )
}
