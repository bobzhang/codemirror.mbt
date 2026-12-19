///|
fn resolve(name : String) -> @syntax.Tokenizer? {
  match name {
    "javascript" => Some(@javascript.mode().tokenizer())
    "css" => Some(@css.mode().tokenizer())
    "ruby" => Some(@ruby.mode().tokenizer())
    "markdown" => Some(@markdown.mode().tokenizer())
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
