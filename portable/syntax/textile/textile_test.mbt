///|
fn show(source : String) -> String {
  @syntax.render(source, @textile.mode().tokenizer().tokenize(source)[:])
}

///|
test "blocks, lists, tables and phrase modifiers" {
  inspect(
    show(
      (
        #|h1. Textile heading
        #|
        #|p(class#id). A paragraph with *strong*, _emphasis_, **bold**, __italic__, -deleted-, +inserted+, ^sup^ and ~sub~.
        #|
        #|bq. A block quote with *strong*
        #|and a second line.
        #|
        #|* bullet one
        #|** nested bullet
        #|# numbered
        #|## nested numbered
        #|
        #|"link text":http://example.com and !image.png(alt)! (c) <b>raw</b>
        #|
        #||_. Header |_. Other |
        #|| cell | @code@ |
        #|
        #|bc. block code
        #|  continued
        #|
        #|notextile. <b>raw</b>
        #|
        #|fn1. Footnote text.[1]
        #|
        #|[example]http://example.com
        #|- term := definition ??cite?? ==raw *text*==
      ),
    ),
    content=(
      #|1|[heading h1.] [heading Textile heading]
      #|2|
      #|3|[meta p][attribute (class#id)][meta .] A paragraph with [strong *strong*], [emphasis _emphasis_], [strong **bold**], [emphasis __italic__], [deleted -deleted-], [inserted +inserted+], ^sup^ and ~sub~.
      #|4|
      #|5|[meta bq.] [quote A block quote with ][strong *strong*]
      #|6|[quote and a second line.]
      #|7|
      #|8|[punctuation *] bullet one
      #|9|[punctuation **] nested bullet
      #|10|[punctuation #] numbered
      #|11|[punctuation ##] nested numbered
      #|12|
      #|13|[link "link text":http://example.com] and [link !image.png(alt)!] [escape (c)] [tag <b>]raw[tag </b>]
      #|14|
      #|15|[punctuation |][meta _.] Header [punctuation |][meta _.] Other [punctuation |]
      #|16|[punctuation |] cell [punctuation |] [string @code@] [punctuation |]
      #|17|
      #|18|[meta bc.] [string block code]
      #|19|[string   continued]
      #|20|
      #|21|[meta notextile.] [string <b>raw</b>]
      #|22|
      #|23|[meta fn1.] Footnote text.[link [1]]
      #|24|
      #|25|[link [example]http://example.com]
      #|26|[punctuation -] term [punctuation :=] definition [emphasis ??cite??] [string ==raw *text*==]
      #|
    ),
  )
}

///|
test "extended blocks run to the next signature" {
  inspect(
    show(
      (
        #|bc.. code
        #|
        #|still *code*
        #|p. Back to text.
        #|plain *continued*
        #|
        #|done
      ),
    ),
    content=(
      #|1|[meta bc..] [string code]
      #|2|
      #|3|[string still *code*]
      #|4|[meta p.] Back to text.
      #|5|plain [strong *continued*]
      #|6|
      #|7|done
      #|
    ),
  )
}
