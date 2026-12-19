///|
fn show(source : String) -> String {
  @syntax.render(source, @sieve.mode().tokenizer().tokenize(source)[:])
}

///|
test "commands, tests and tags" {
  inspect(
    show(
      (
        #|# comment
        #|require ["fileinto", "reject", "variables"];
        #|if allof (header :contains "subject" "spam",
        #|          not exists "X-Ok") {
        #|  fileinto "Junk";
        #|  stop;
        #|} elsif size :over 100K {
        #|  set "who" "${1}";
        #|  redirect "a\"b\\c@example.com";
        #|} else { keep; }
        #|if true { discard; } /* inline */ ?
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[keyword require] [punctuation [][string "fileinto"][punctuation ,] [string "reject"][punctuation ,] [string "variables"][punctuation ];]
      #|3|[keyword if] [keyword allof] [punctuation (][function header] [attribute :contains] [string "subject"] [string "spam"][punctuation ,]
      #|4|          [keyword not] [function exists] [string "X-Ok"][punctuation )] [punctuation {]
      #|5|  [function fileinto] [string "Junk"][punctuation ;]
      #|6|  [keyword stop][punctuation ;]
      #|7|[punctuation }] [keyword elsif] [function size] [attribute :over] [number 100K] [punctuation {]
      #|8|  [function set] [string "who"] [string "][variable ${1}][string "][punctuation ;]
      #|9|  [function redirect] [string "a][escape \"][string b][escape \\][string c@example.com"][punctuation ;]
      #|10|[punctuation }] [keyword else] [punctuation {] [function keep][punctuation ;] [punctuation }]
      #|11|[keyword if] [variable+builtin+readonly true] [punctuation {] [function discard][punctuation ;] [punctuation }] [comment /* inline */] [invalid ?]
      #|
    ),
  )
}

///|
test "multi-line strings and comments" {
  inspect(
    show(
      (
        #|reject text: # note
        #|Dear ${name},
        #|..a dotted line
        #|.
        #|;
        #|/* a block
        #|   comment */ keep;
        #|vacation "two
        #|lines";
        #|reject text: junk
        #|.
      ),
    ),
    content=(
      #|1|[function reject] [string text:] [comment # note]
      #|2|[string Dear ][variable ${name}][string ,]
      #|3|[escape .][string .a dotted line]
      #|4|[string .]
      #|5|[punctuation ;]
      #|6|[comment /* a block]
      #|7|[comment    comment */] [function keep][punctuation ;]
      #|8|[function vacation] [string "two]
      #|9|[string lines"][punctuation ;]
      #|10|[function reject] [string text:] [invalid junk]
      #|11|[string .]
      #|
    ),
  )
}

///|
test "review: TEXT: in upper case" {
  inspect(
    show(
      (
        #|vacation TEXT:
        #|Away until Monday.
        #|.
        #|;
      ),
    ),
    content=(
      #|1|[function vacation] [string TEXT:]
      #|2|[string Away until Monday.]
      #|3|[string .]
      #|4|[punctuation ;]
      #|
    ),
  )
}
