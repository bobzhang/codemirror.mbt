///|
fn show(source : String) -> String {
  @syntax.render(source, @ntriples.mode().tokenizer().tokenize(source)[:])
}

///|
test "triples and quads" {
  inspect(
    show(
      (
        #|# A comment line
        #|<http://ex.org/s> <http://ex.org/p> "lit"@en-GB .
        #|_:b1 <http://ex.org/p#frag> "typed\t\u00E9\"x"^^<http://www.w3.org/2001/XMLSchema#string> .
        #|<http://ex.org/s> <http://ex.org/p> _:b2.
        #|<http://ex.org/s> <http://ex.org/p> <http://ex.org/o> <http://ex.org/graph> . # trailing
        #|<http://ex.org/s> <http://ex.org/p> "unterminated
      ),
    ),
    content=(
      #|1|[comment # A comment line]
      #|2|[link <http://ex.org/s>] [property <http://ex.org/p>] [string "lit"][meta @en-GB] [punctuation .]
      #|3|[variable _:b1] [property <http://ex.org/p#frag>] [string "typed][escape \t\u00E9\"][string x"][operator ^^][link <http://www.w3.org/2001/XMLSchema#string>] [punctuation .]
      #|4|[link <http://ex.org/s>] [property <http://ex.org/p>] [variable _:b2][punctuation .]
      #|5|[link <http://ex.org/s>] [property <http://ex.org/p>] [link <http://ex.org/o>] [link <http://ex.org/graph>] [punctuation .] [comment # trailing]
      #|6|[link <http://ex.org/s>] [property <http://ex.org/p>] [string "unterminated]
      #|
    ),
  )
}
