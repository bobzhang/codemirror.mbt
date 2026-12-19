///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "ruby" => Some(@ruby.mode().tokenizer())
    "markdown" => Some(@markdown.mode().tokenizer())
    "stylus" => Some(@stylus.mode().tokenizer())
    _ => None
  }
}

///|
fn show(source : String) -> String {
  let tokenizer = @slim.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "slim" {
  inspect(
    show(
      (
        #|doctype html
        #|html lang="en"
        #|  head
        #|    title = @title
        #|    javascript:
        #|      var x = 1;
        #|      var y = "#{@v}";
        #|  body
        #|    / comment
        #|      nested
        #|    /! html comment
        #|    #main.container data-id=42 data-x=[1, 2]
        #|      h1.title Hello #{@name}!
        #|        more text
        #|      - @items.each do |item|
        #|        li = link_to item.name, item_path(item)
        #|      == render 'footer',
        #|        locals: 1
        #|      p class="note #{cls}" Text with | pipe
        #|      | Plain text line
        #|        continued
        #|      a href="/x" title='y' checked=true Link
        #|      a(href=url title="t") Link
        #|      a[href=url
        #|        title="t"] Link
        #|      ul: li: a Link
        #|      img/
        #|      = yield
        #|      <p>raw <b>html</b></p>
        #|      markdown:
        #|        # heading
        #|
        #|        text
      ),
    ),
    content=(
      #|1|[keyword doctype] html
      #|2|[tag html] [attribute lang]=[string "en"]
      #|3|  [tag head]
      #|4|    [tag title] [operator =] [variable @title]
      #|5|    [keyword javascript:]
      #|6|      [keyword var] [variable+declaration x] [operator =] [number 1][punctuation ;]
      #|7|      [keyword var] [variable+declaration y] [operator =] [string "]#{[variable @v]}[string ";]
      #|8|  [tag body]
      #|9|    [comment / comment]
      #|10|      [comment nested]
      #|11|    [comment /! html comment]
      #|12|    [attribute #main.container] [attribute data-id]=[number 42] [attribute data-x]=[punctuation [][number 1][punctuation ,] [number 2][punctuation ]]
      #|13|      [tag h1][attribute .title] Hello #{[variable @name]}!
      #|14|        [tag more] text
      #|15|      [operator -] [variable @items][punctuation .][property each] [keyword do] [punctuation |][variable+declaration item][punctuation |]
      #|16|        [tag li] [operator =] [variable link_to] [variable item][punctuation .][property name][punctuation ,] [function item_path][punctuation (][variable item][punctuation )]
      #|17|      [operator ==] [variable render] [string 'footer'][punctuation ,]
      #|18|        [variable+readonly locals:] [number 1]
      #|19|      [tag p] [attribute class]=[string "note ]#{[variable cls]}[string "] Text with | pipe
      #|20|      | Plain text line
      #|21|        continued
      #|22|      [tag a] [attribute href]=[string "/x"] [attribute title]=[string 'y'] [attribute checked]=[keyword true] Link
      #|23|      [tag a]([attribute href]=[variable url] [attribute title]=[string "t"]) Link
      #|24|      [tag a][[attribute href]=[variable url]
      #|25|        [attribute title]=[string "t"]] Link
      #|26|      [tag ul][operator :] [tag li][operator :] [tag a] Link
      #|27|      [tag img]/
      #|28|      [operator =] [keyword yield]
      #|29|      [punctuation <][tag p][punctuation >]raw [punctuation <][tag b][punctuation >]html[punctuation </][tag b][punctuation ></][tag p][punctuation >]
      #|30|      [keyword markdown:]
      #|31|        [heading # heading]
      #|32|
      #|33|        text
      #|
    ),
  )
}

///|
test "a name never ends inside a character" {
  // CodeMirror's name characters leave out surrogates, so `:` and the emoji
  // after it are not part of the tag.
  inspect(
    show("a:😀"),
    content=(
      #|1|[tag a][operator :]😀
      #|
    ),
  )
}

///|
test "a filter's language sees indentation past the filter's own" {
  // As in CodeMirror: Stylus sees `color red` indented under `.app`, so a
  // declaration, and Markdown an indented code block.
  inspect(
    show(
      (
        #|styl:
        #|  .app
        #|    color red
        #|    margin 0
        #|markdown:
        #|  text
        #|
        #|      code
        #|p after
      ),
    ),
    content=(
      #|1|[keyword styl:]
      #|2|  [meta .app]
      #|3|    [property color] [variable+builtin+readonly red]
      #|4|    [property margin] [number 0]
      #|5|[keyword markdown:]
      #|6|  text
      #|7|
      #|8|      [string code]
      #|9|[tag p] after
      #|
    ),
  )
}

///|
test "text after a filter's name sets the filter's indentation" {
  // As in CodeMirror, the text's column is the filter's indentation: a line
  // indented as far stays in the filter, and one indented less is Slim.
  inspect(
    show(
      (
        #|javascript: var x = 1
        #|            var y = 2
        #|p after
      ),
    ),
    content=(
      #|1|[keyword javascript:] [keyword var] [variable+declaration x] [operator =] [number 1]
      #|2|            [keyword var] [variable+declaration y] [operator =] [number 2]
      #|3|[tag p] after
      #|
    ),
  )
}

///|
test "a string in an interpolation may hold a brace" {
  inspect(
    show(
      (
        #|p Hello #{"a#{"}"}"}!
        #|- x = 1
      ),
    ),
    content=(
      #|1|[tag p] Hello #{[string "a][escape #{][string "}"][escape }][string "]}!
      #|2|[operator -] [variable x] [operator =] [number 1]
      #|
    ),
  )
}

///|
test "a backslash continues a quoted value on the next line" {
  inspect(
    show(
      (
        #|p title="hello \
        #|  world" Text
        #|a(href="x \
        #|  y" b=1) t
        #|p c="d\\
        #|e
      ),
    ),
    content=(
      #|1|[tag p] [attribute title]=[string "hello ]\
      #|2|  [string world"] Text
      #|3|[tag a]([attribute href]=[string "x ]\
      #|4|  [string y"] [attribute b]=[number 1]) t
      #|5|[tag p] [attribute c]=[string "d\\]
      #|6|[tag e]
      #|
    ),
  )
}
