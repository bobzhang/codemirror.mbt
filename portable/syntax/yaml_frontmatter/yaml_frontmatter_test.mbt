///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "yaml" => Some(@yaml.mode().tokenizer())
    "gfm" => Some(@markdown.mode(gfm=true).tokenizer())
    "markdown" => Some(@markdown.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String, base? : String) -> String {
  let tokenizer = @yaml_frontmatter.mode(base?, resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "front matter" {
  inspect(
    show(
      (
        #|
        #|---
        #|title: Hello
        #|tags: [a, b]
        #|...
        #|Heading
        #|=======
        #|
        #|Some ~~text~~ and `code`.
        #|---
      ),
    ),
    content=(
      #|1|
      #|2|[meta ---]
      #|3|[property title][punctuation :] [string Hello]
      #|4|[property tags][punctuation :] [punctuation [][string a][punctuation ,] [string b][punctuation ]]
      #|5|[meta ...]
      #|6|[heading Heading]
      #|7|[heading =======]
      #|8|
      #|9|[heading Some ][deleted ~~text~~][heading  and ][string `code`][heading .]
      #|10|[heading ---]
      #|
    ),
  )
}

///|
test "no front matter" {
  inspect(
    show(
      base="markdown",
      (
        #|# Title
        #|---
        #|key: value
      ),
    ),
    content=(
      #|1|[heading # Title]
      #|2|[punctuation ---]
      #|3|key: value
      #|
    ),
  )
  inspect(
    show(
      (
        #| ---
        #|key: value
      ),
    ),
    content=(
      #|1| [punctuation ---]
      #|2|key: value
      #|
    ),
  )
}
