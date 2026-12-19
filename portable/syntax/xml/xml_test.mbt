///|
fn show(
  source : String,
  html~ : Bool = false,
  match_tags~ : Bool = false,
) -> String {
  let tokenizer = @xml.mode(html~, match_tags~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "xml" {
  inspect(
    show(
      (
        #|<?xml version="1.0" encoding="UTF-8"?>
        #|<!DOCTYPE note [
        #|  <!ENTITY e "value">
        #|]>
        #|<!-- a comment
        #|     on two lines -->
        #|<ns:catalog xmlns:xsi="http://www.w3.org" version='2' bad=x>
        #|  <title lang="en &amp; fr">XML &amp; Friends &#x1F; & more</title>
        #|  <data><![CDATA[Raw <b>markup</b>
        #|  & stuff]]></data>
        #|  <empty/>
        #|  <multi a="one
        #|two" b>text</multi>
        #|  <unclosed attr="x"
        #|</ns:catalog>
      ),
    ),
    content=(
      #|1|[meta <?xml version="1.0" encoding="UTF-8"?>]
      #|2|[meta <!DOCTYPE note []
      #|3|[meta   <!ENTITY e "value">]
      #|4|[meta ]>]
      #|5|[comment <!-- a comment]
      #|6|[comment      on two lines -->]
      #|7|[punctuation <][tag ns:catalog] [attribute xmlns:xsi][operator =][string "http://www.w3.org"] [attribute version][operator =][string '2'] [attribute bad][operator =][invalid x][punctuation >]
      #|8|  [punctuation <][tag title] [attribute lang][operator =][string "en ][escape &amp;][string  fr"][punctuation >]XML [escape &amp;] Friends [escape &#x1F;] & more[punctuation </][tag title][punctuation >]
      #|9|  [punctuation <][tag data][punctuation >][meta <![CDATA[][string Raw <b>markup</b>]
      #|10|[string   & stuff][meta ]]>][punctuation </][tag data][punctuation >]
      #|11|  [punctuation <][tag empty][punctuation />]
      #|12|  [punctuation <][tag multi] [attribute a][operator =][string "one]
      #|13|[string two"] [attribute b][punctuation >]text[punctuation </][tag multi][punctuation >]
      #|14|  [punctuation <][tag unclosed] [attribute attr][operator =][string "x"]
      #|15|[punctuation </][tag ns:catalog][punctuation >]
      #|
    ),
  )
}

///|
test "html" {
  inspect(
    show(
      html=true,
      (
        #|<!doctype html>
        #|<LINK rel=stylesheet href="a.css">
        #|<script>
        #|  if (a < b && c) { x = "</div>" }
        #|</SCRIPT>
        #|<style>p > a { color: red }</style>
        #|<p class=x>a <b>c</b> &copy;
      ),
    ),
    content=(
      #|1|[meta <!doctype html>]
      #|2|[punctuation <][tag LINK] [attribute rel][operator =][string stylesheet] [attribute href][operator =][string "a.css"][punctuation >]
      #|3|[punctuation <][tag script][punctuation >]
      #|4|  if (a < b && c) { x = "</div>" }
      #|5|[punctuation </][tag SCRIPT][punctuation >]
      #|6|[punctuation <][tag style][punctuation >]p > a { color: red }[punctuation </][tag style][punctuation >]
      #|7|[punctuation <][tag p] [attribute class][operator =][string x][punctuation >]a [punctuation <][tag b][punctuation >]c[punctuation </][tag b][punctuation >] [escape &copy;]
      #|
    ),
  )
}

///|
test "matched tags" {
  inspect(
    show(
      match_tags=true,
      (
        #|<a><b></b></c>
        #|<d>
        #|</a>
      ),
    ),
    content=(
      #|1|[punctuation <][tag a][punctuation ><][tag b][punctuation ></][tag b][punctuation ></][invalid c][punctuation >]
      #|2|[punctuation <][tag d][punctuation >]
      #|3|[punctuation </][invalid a][punctuation >]
      #|
    ),
  )
  inspect(
    show(
      html=true,
      match_tags=true,
      (
        #|<ul><li>one<li>two</ul>
        #|<p>text<div>block</div></p>
        #|<br><img src=x></br>
      ),
    ),
    content=(
      #|1|[punctuation <][tag ul][punctuation ><][tag li][punctuation >]one[punctuation <][tag li][punctuation >]two[punctuation </][tag ul][punctuation >]
      #|2|[punctuation <][tag p][punctuation >]text[punctuation <][tag div][punctuation >]block[punctuation </][tag div][punctuation ></][invalid p][punctuation >]
      #|3|[punctuation <][tag br][punctuation ><][tag img] [attribute src][operator =][string x][punctuation ></][invalid br][punctuation >]
      #|
    ),
  )
}

///|
test "raw-text elements are matched" {
  inspect(
    show(
      html=true,
      match_tags=true,
      (
        #|<p><script>x</script></p>
      ),
    ),
    content=(
      #|1|[punctuation <][tag p][punctuation ><][tag script][punctuation >]x[punctuation </][tag script][punctuation ></][tag p][punctuation >]
      #|
    ),
  )
}

///|
test "a < before a digit starts no tag" {
  inspect(
    show(
      html=true,
      (
        #|<p>Use <5g
        #|of salt</p>
      ),
    ),
    content=(
      #|1|[punctuation <][tag p][punctuation >]Use <5g
      #|2|of salt[punctuation </][tag p][punctuation >]
      #|
    ),
  )
}

///|
test "an unquoted value takes a slash, as in HTML" {
  // The HTML tokenizer's unquoted attribute value state appends `/`, so
  // `id=x/>` sets `id` to `x/` and the tag is not self-closing.
  inspect(
    show(
      html=true,
      (
        #|<div id=x/>
      ),
    ),
    content=(
      #|1|[punctuation <][tag div] [attribute id][operator =][string x/][punctuation >]
      #|
    ),
  )
}
