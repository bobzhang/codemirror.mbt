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
      // A body: after its opening brace, to its closing brace or to the end
      // of the line before it.
      Declaration => {
        let last = lines[r.to.line]
        guard lines[r.from.line][r.from.ch - 1] == '{' &&
          (r.to.ch == last.length() || last[r.to.ch] == '}') else {
          fail("\{language}: \{key(r.from)}-\{key(r.to)} is not a body")
        }
        "Declaration"
      }
      BlockComment => "BlockComment"
      LineComments => "LineComments"
      Region => "Region"
      Indentation => "Indentation"
      Heading => "Heading"
      String => "String"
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
      #|Declaration 0:18-8:0
      #|String 2:28-6:7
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
      #|String 1:9-7:8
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

///|
test "a closing bracket the sink merged with the host's text still counts" {
  inspect(
    embedded_folds(
      "htmlmixed", "<script>function f() {\n  return 1\n}</script>",
    ),
    content="Brackets 0:22-2:0",
  )
}

///|
test "blocks: one line's script ends there; two on a line stay apart" {
  inspect(
    embedded_folds("htmlmixed", "<script>// a</script>\n<script>// b</script>"),
    content="",
  )
  inspect(
    embedded_folds(
      "htmlmixed", "<script>x()</script><script>function g() {\n  x()\n}\n</script>",
    ),
    content="Brackets 0:42-2:0",
  )
}

///|
test "a host that skips blank lines inside a block keeps it open" {
  inspect(
    embedded_folds("haml", "<script>function f() {\n\n  return 1\n}\n</script>"),
    content="Brackets 0:22-3:0",
  )
}

///|
test "comments and regions in an indented fence, in the document's offsets" {
  inspect(
    embedded_folds(
      "markdown",
      (
        #|- item
        #|  ```js
        #|  /* a
        #|   b */
        #|  // #region
        #|  x
        #|  // #endregion
        #|  ```
      ),
    ),
    content=(
      #|BlockComment 2:4-3:5
      #|Region 4:12-6:15
    ),
  )
}

///|
test "folding deeply nested fences does not exhaust the stack" {
  // Each `~~~md` line opens a Markdown block inside the one before; the fold
  // pass records the embeds of every line, and embeds nest at most 16 deep.
  let depth = 20_000
  let text = "~~~md\n".repeat(depth) + "test"
  let folds = @fold.collect(@languages.tokenizer("markdown").unwrap(), text)
  // What matters is that it returns; the unclosed fences fold nothing.
  assert_eq(folds.total, 0)
}
