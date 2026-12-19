///|
fn show(source : String) -> String {
  let resolve = name => {
    match name {
      "javascript" => Some(@javascript.mode().tokenizer())
      "css" => Some(@css.mode().tokenizer())
      _ => None
    }
  }
  let tokenizer = @htmlmixed.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "script and style" {
  inspect(
    show(
      (
        #|<script>
        #|  var x = "a"; // note
        #|</script>
        #|<style type="text/css">p { color: red }</style>
        #|<p onclick="f()">text</p>
      ),
    ),
    content=(
      #|1|[punctuation <][tag script][punctuation >]
      #|2|  [keyword var] [variable+declaration x] [operator =] [string "a"][punctuation ;] [comment // note]
      #|3|[punctuation </][tag script][punctuation >]
      #|4|[punctuation <][tag style] [attribute type][operator =][string "text/css"][punctuation >][tag p] [punctuation {] [property color][punctuation :] [variable+builtin+readonly red] [punctuation }</][tag style][punctuation >]
      #|5|[punctuation <][tag p] [attribute onclick][operator =][string "f()"][punctuation >]text[punctuation </][tag p][punctuation >]
      #|
    ),
  )
}

///|
test "the start tag's attributes choose the language" {
  inspect(
    show(
      (
        #|<script type="text/template">var x</script>
        #|<script type=text/template>var x</script>
        #|<script lang="babel" type="x">var x</script>
        #|<style type="text/less">a { b: c }</style>
        #|<script data-x=" type='y'">var x</script>
        #|<SCRIPT TYPE="x">var x</Script >
      ),
    ),
    content=(
      #|1|[punctuation <][tag script] [attribute type][operator =][string "text/template"][punctuation >]var x[punctuation </][tag script][punctuation >]
      #|2|[punctuation <][tag script] [attribute type][operator =][string text/template][punctuation >]var x[punctuation </][tag script][punctuation >]
      #|3|[punctuation <][tag script] [attribute lang][operator =][string "babel"] [attribute type][operator =][string "x"][punctuation >][keyword var] [variable+declaration x][punctuation </][tag script][punctuation >]
      #|4|[punctuation <][tag style] [attribute type][operator =][string "text/less"][punctuation >]a { b: c }[punctuation </][tag style][punctuation >]
      #|5|[punctuation <][tag script] [attribute data-x][operator =][string " type='y'"][punctuation >]var x[punctuation </][tag script][punctuation >]
      #|6|[punctuation <][tag SCRIPT] [attribute TYPE][operator =][string "x"][punctuation >][keyword var] [variable+declaration x][punctuation </][tag Script] [punctuation >]
      #|
    ),
  )
}

///|
test "a start tag over several lines" {
  inspect(
    show(
      (
        #|<script
        #|  type="text/plain"
        #|>var x</script>
        #|<script
        #|type="text/plain">var x</script>
        #|<script src="a.js"
        #|  async>
        #|var y
        #|</script>
      ),
    ),
    content=(
      #|1|[punctuation <][tag script]
      #|2|  [attribute type][operator =][string "text/plain"]
      #|3|[punctuation >]var x[punctuation </][tag script][punctuation >]
      #|4|[punctuation <][tag script]
      #|5|[attribute type][operator =][string "text/plain"][punctuation >][keyword var] [variable+declaration x][punctuation </][tag script][punctuation >]
      #|6|[punctuation <][tag script] [attribute src][operator =][string "a.js"]
      #|7|  [attribute async][punctuation >]
      #|8|[keyword var] [variable+declaration y]
      #|9|[punctuation </][tag script][punctuation >]
      #|
    ),
  )
}

///|
test "the content ends at the first end tag" {
  inspect(
    show(
      (
        #|<script>var s = "</script>"; f()</script>
        #|<script>/* a
        #|</ script> */ x</script>
        #|<script/>var x</script>
        #|<style>
        #|
        #|p { color: red }</style><script>x</script>
      ),
    ),
    content=(
      #|1|[punctuation <][tag script][punctuation >][keyword var] [variable+declaration s] [operator =] [string "][punctuation </][tag script][punctuation >]"; f()[punctuation </][tag script][punctuation >]
      #|2|[punctuation <][tag script][punctuation >][comment /* a]
      #|3|</ script> */ x[punctuation </][tag script][punctuation >]
      #|4|[punctuation <][tag script][punctuation />]var x[punctuation </][tag script][punctuation >]
      #|5|[punctuation <][tag style][punctuation >]
      #|6|
      #|7|[tag p] [punctuation {] [property color][punctuation :] [variable+builtin+readonly red] [punctuation }</][tag style][punctuation ><][tag script][punctuation >][variable x][punctuation </][tag script][punctuation >]
      #|
    ),
  )
}

///|
test "unknown languages stay plain" {
  let tokenizer = @htmlmixed.mode().tokenizer()
  let source =
    #|<script>var x</script>
    #|<style>p { }</style>
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[punctuation <][tag script][punctuation >]var x[punctuation </][tag script][punctuation >]
      #|2|[punctuation <][tag style][punctuation >]p { }[punctuation </][tag style][punctuation >]
      #|
    ),
  )
}

///|
test "attribute" {
  debug_inspect(
    [
      @htmlmixed.attribute(" type=\"a\"", "type"),
      @htmlmixed.attribute(" type = ' a b ' ", "type"),
      @htmlmixed.attribute(" type=a", "type"),
      @htmlmixed.attribute("type=\"a\"", "type"),
      @htmlmixed.attribute(" type=\"a", "type"),
      @htmlmixed.attribute(" x type=\"b\"", "type"),
      @htmlmixed.attribute(" TYPE=\"b\"", "type"),
      @htmlmixed.attribute(" typed=\"a\" type=\"b\"", "type"),
      @htmlmixed.attribute(" type=text/plain defer", "type"),
      @htmlmixed.attribute(" type=\"\" type=\"b\"", "type"),
      @htmlmixed.attribute(" type= \"\" type=\"b\"", "type"),
      @htmlmixed.attribute(" type=", "type"),
      @htmlmixed.attribute(" type= ", "type"),
    ],
    // What CodeMirror's regular expression gives for each.
    content=(
      #|[
      #|  "a",
      #|  "a b",
      #|  "a",
      #|  "",
      #|  "a",
      #|  "b",
      #|  "",
      #|  "b",
      #|  "text/plain defer",
      #|  "b",
      #|  "",
      #|  "",
      #|  "",
      #|]
    ),
  )
}

///|
test "a start tag over many lines keeps a bounded text" {
  let source = "<script\n" + " type=\"x\"\n".repeat(20000) + ">var x</script>"
  let tokenizer = @htmlmixed.mode().tokenizer()
  let lines = tokenizer.tokenize(source)
  inspect(lines.length(), content="20002")
}
