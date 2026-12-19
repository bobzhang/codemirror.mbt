// The embedded block reads ahead through `TokenSink::embed`'s `following`.

///|
fn render_embedded(source : String) -> String {
  let tokenizer = @rst.mode(resolve=name => {
    match name {
      "stylus" => Some(@stylus.mode().tokenizer())
      "rst" => Some(@rst.mode().tokenizer())
      "markdown" => Some(@markdown.mode().tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "embedded blocks highlight as before the move to `following`" {
  inspect(
    render_embedded(
      (
        #|.. code-block:: markdown
        #|
        #|   Heading
        #|   -------
        #|
        #|     indented code
        #|   Last
        #|   ===
        #|
        #|.. code-block:: stylus
        #|
        #|   body
        #|     color red
        #|
        #|   a
        #|Title
        #|=====
        #|
        #|.. code-block:: rst
        #|
        #|   Inner
        #|   =====
        #|
        #|   *text*
      ),
    ),
    content=(
      #|1|[meta .. ][keyword code-block][meta ::] markdown
      #|2|
      #|3|   [heading Heading]
      #|4|   [heading -------]
      #|5|
      #|6|     indented code
      #|7|   [heading Last]
      #|8|   [heading ===]
      #|9|
      #|10|[meta .. ][keyword code-block][meta ::] stylus
      #|11|
      #|12|   [tag body]
      #|13|     [property color] [variable+builtin+readonly red]
      #|14|
      #|15|   [tag a]
      #|16|[heading Title]
      #|17|[heading =====]
      #|18|
      #|19|[meta .. ][keyword code-block][meta ::] rst
      #|20|
      #|21|   [heading Inner]
      #|22|   [heading =====]
      #|23|
      #|24|   [emphasis *text*]
      #|
    ),
  )
}

///|
/// A host that reads no lines ahead and runs rst over every line.
fn no_lookahead_host() -> @syntax.Tokenizer {
  let rst = @rst.mode().tokenizer()
  @syntax.Mode::new("host", initial=rst.initial, lookahead=0, tokenize_line=(
    line,
    state,
    sink,
  ) => sink.embed(0, rst, line, state)).tokenizer()
}

///|
test "rst embedded without lookahead skips the underline check" {
  let source =
    #|Title
    #|=====
  let tokenizer = no_lookahead_host()
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|Title
      #|2|[heading =====]
      #|
    ),
  )
}
