// Folds inside embedded languages are in the document's own offsets: a
// bracket range starts right after its opening bracket and ends at its
// closing one, in the document's line, whatever the host stripped before
// tokenizing the embedded text.

///|
/// The ranges of `text` in `language`; every bracket range is checked
/// against the document's own lines.
fn embedded_folds(language : String, text : String) -> String raise {
  let tokenizer = @languages.tokenizer(language).unwrap()
  let lines = @syntax.lines(text)
  let out = []
  for r in @fold.collect(tokenizer, text).ranges {
    let kind = match r.kind {
      Brackets => {
        let open = lines[r.from.line][r.from.ch - 1]
        let close = lines[r.to.line][r.to.ch]
        let pair = "\{open.unsafe_to_char()}\{close.unsafe_to_char()}"
        guard pair is ("{}" | "[]" | "()") else {
          fail(
            "\{language}: \{key(r.from)}-\{key(r.to)} is not between brackets: \{pair}",
          )
        }
        "Brackets"
      }
      BlockComment => "BlockComment"
      LineComments => "LineComments"
      Region => "Region"
      Indentation => "Indentation"
      Heading => "Heading"
    }
    out.push("\{kind} \{key(r.from)}-\{key(r.to)}")
  }
  out.join("\n")
}

///|
test "MoonBit: a #| block in another language, past its prefix" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|fn f() -> String {
        #|  // language = javascript
        #|  let js = #|function g(a) {
        #|    #|  return [
        #|    #|    a,
        #|    #|  ]
        #|    #|}
        #|  js
        #|}
      ),
    ),
    content=(
      #|Brackets 0:18-8:0
      #|Brackets 2:28-6:6
      #|Brackets 3:16-5:8
    ),
  )
}

///|
test "Markdown: a fenced block, indented in a list too" {
  inspect(
    embedded_folds(
      "markdown",
      (
        #|# T
        #|```js
        #|function g() {
        #|  return 1
        #|}
        #|```
        #|- item
        #|  ```js
        #|  f({
        #|  })
        #|  ```
      ),
    ),
    content=(
      #|Heading 0:3-10:5
      #|Brackets 2:14-4:0
      #|Brackets 8:5-9:2
    ),
  )
}

///|
test "HTML: script and style, from the tag's line on" {
  inspect(
    embedded_folds(
      "htmlmixed",
      (
        #|<html>
        #|<script>function g() {
        #|  return [
        #|    1,
        #|  ]
        #|}
        #|</script>
        #|<style>
        #|a {
        #|  color: red;
        #|}
        #|</style>
        #|</html>
      ),
    ),
    content=(
      #|Brackets 1:22-5:0
      #|Brackets 2:10-4:2
      #|Brackets 8:3-10:0
    ),
  )
}

///|
test "nested: a fence in Markdown in a MoonBit #| block" {
  inspect(
    embedded_folds(
      "moonbit",
      (
        #|// language = markdown
        #|let doc =
        #|  #|# Title
        #|  #|```js
        #|  #|f({
        #|  #|})
        #|  #|```
        #|  #|text
      ),
    ),
    content=(
      #|Heading 2:11-7:8
      #|Brackets 4:7-5:4
    ),
  )
}

///|
test "two blocks of one language apart fold apart" {
  inspect(
    embedded_folds(
      "markdown",
      (
        #|```js
        #|f({
        #|```
        #|```js
        #|})
        #|```
      ),
    ),
    content="",
  )
}
