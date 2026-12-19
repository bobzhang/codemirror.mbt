///|
fn show(source : String) -> String {
  @syntax.render(source, @asn1.mode().tokenizer().tokenize(source)[:])
}

///|
test "a module" {
  inspect(
    show(
      (
        #|MyModule DEFINITIONS AUTOMATIC TAGS ::= BEGIN
        #|  -- a comment -- Rec ::= SEQUENCE {
        #|    a INTEGER (0..255) OPTIONAL, -- trailing
        #|    b OCTET STRING DEFAULT '0A'H,
        #|    c BIT STRING ::= '1010'B, ...
        #|    d UTF8String DEFAULT "say ""hi""
        #| twice" | x ^ y
        #|  }
        #|  /* a block
        #|     comment */ obj OBJECT-TYPE
        #|    MAX-ACCESS read-only
        #|    STATUS current
        #|  ::= { foo 1 }
        #|  v REAL ::= 3.14e-2
        #|END
      ),
    ),
    content=(
      #|1|[meta+declaration MyModule] [keyword DEFINITIONS] [keyword AUTOMATIC] [keyword TAGS] [operator ::=] [keyword BEGIN]
      #|2|  [comment -- a comment --] [type+declaration Rec] [operator ::=] [keyword SEQUENCE] [punctuation {]
      #|3|    [variable a] [type+builtin INTEGER] [punctuation (][number 0][operator ..][number 255][punctuation )] [keyword OPTIONAL][punctuation ,] [comment -- trailing]
      #|4|    [variable b] [type+builtin OCTET] [type+builtin STRING] [keyword DEFAULT] [string '0A'H][punctuation ,]
      #|5|    [variable c] [type+builtin BIT] [type+builtin STRING] [operator ::=] [string '1010'B][punctuation ,] [punctuation ...]
      #|6|    [variable d] [type+builtin UTF8String] [keyword DEFAULT] [string "say ][escape ""][string hi][escape ""]
      #|7|[string  twice"] [operator |] [variable x] [operator ^] [variable y]
      #|8|  [punctuation }]
      #|9|  [comment /* a block]
      #|10|[comment      comment */] [variable obj] [keyword OBJECT-TYPE]
      #|11|    [keyword MAX-ACCESS] [variable+builtin+readonly read-only]
      #|12|    [keyword STATUS] [variable+builtin+readonly current]
      #|13|  [operator ::=] [punctuation {] [variable foo] [number 1] [punctuation }]
      #|14|  [variable v] [type+builtin REAL] [operator ::=] [number 3.14e-2]
      #|15|[keyword END]
      #|
    ),
  )
}

///|
test "review: `/*/` does not close itself" {
  inspect(
    show(
      (
        #|/*/
        #|still a comment */ A
      ),
    ),
    content=(
      #|1|[comment /*/]
      #|2|[comment still a comment */] [type A]
      #|
    ),
  )
}

///|
test "review: a real before a range stays whole" {
  inspect(
    show("R ::= REAL (0.0..1.0)"),
    content=(
      #|1|[type+declaration R] [operator ::=] [type+builtin REAL] [punctuation (][number 0.0][operator ..][number 1.0][punctuation )]
      #|
    ),
  )
}
