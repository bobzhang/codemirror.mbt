///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "moonbit" | "mbt" => Some(@moonbit.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String, gfm~ : Bool = false) -> String {
  let tokenizer = @markdown.mode(gfm~, resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "fenced code embeds the named language" {
  inspect(
    show(
      (
        #|Text with `code`.
        #|
        #|```moonbit
        #|let x = "a\{b}" // note
        #|```
        #|  ~~~ unknown
        #|  plain *text*
        #|  ~~~
      ),
    ),
    content=(
      #|1|Text with [string `code`].
      #|2|
      #|3|[meta ```moonbit]
      #|4|[keyword let] [variable+declaration x] [operator =] [string "a][escape \{][variable b][escape }][string "] [comment // note]
      #|5|[meta ```]
      #|6|  [meta ~~~ unknown]
      #|7|  [string plain *text*]
      #|8|  [meta ~~~]
      #|
    ),
  )
}

///|
test "underlined headings use the lookahead" {
  inspect(
    show(
      (
        #|Title *one*
        #|===
        #|
        #|Plain line
        #|Subtitle
        #|---
        #|
        #|---
        #|- item **bold**
        #|  more
        #|---
      ),
    ),
    content=(
      #|1|[heading Title ][emphasis *one*]
      #|2|[heading ===]
      #|3|
      #|4|Plain line
      #|5|[heading Subtitle]
      #|6|[heading ---]
      #|7|
      #|8|[punctuation ---]
      #|9|[punctuation -] item [strong **bold**]
      #|10|  more
      #|11|[punctuation ---]
      #|
    ),
  )
}

///|
test "inline syntax" {
  inspect(
    show(
      (
        #|# Head `x`
        #|> quoted [link](http://a.b) \*
        #|- [ ] task ~~gone~~ https://example.com.
        #|1. ![alt](img.png) <b>x</b> <http://x.y>
        #|
        #|[ref]: http://example.com "Title"
        #|
        #|    indented code
      ),
      gfm=true,
    ),
    content=(
      #|1|[heading # Head ][string `x`]
      #|2|[quote > quoted ][link [link]][string (http://a.b)][quote  ][escape \*]
      #|3|[punctuation -] [meta [ ]] task [deleted ~~gone~~] [link https://example.com].
      #|4|[punctuation 1.] [link ![alt]][string (img.png)] [tag <b>]x[tag </b>] [link <http://x.y>]
      #|5|
      #|6|[link [ref]:] [string http://example.com "Title"]
      #|7|
      #|8|    [string indented code]
      #|
    ),
  )
}

///|
test "a block after a list item closes the list" {
  inspect(
    show(
      (
        #|- a
        #|# H
        #|    code
      ),
    ),
    content=(
      #|1|[punctuation -] a
      #|2|[heading # H]
      #|3|    [string code]
      #|
    ),
  )
}

///|
test "a closing fence is indented at most three columns" {
  inspect(
    show(
      (
        #|   ```
        #|      ```
        #|x
        #|   ```
        #|after
      ),
    ),
    content=(
      #|1|   [meta ```]
      #|2|   [string    ```]
      #|3|[string x]
      #|4|   [meta ```]
      #|5|after
      #|
    ),
  )
}
