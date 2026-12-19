///|
fn show(source : String) -> String {
  @syntax.render(source, @yaml.mode().tokenizer().tokenize(source)[:])
}

///|
test "mappings, sequences and scalars" {
  inspect(
    show(
      (
        #|%YAML 1.2
        #|---
        #|# comment
        #|key: value # note
        #|url: http://x.com:80/a#b
        #|list:
        #|  - item 1
        #|  - &anchor item
        #|  - *anchor
        #|  - key: !!str 12
        #|    other: ~
        #|num: -12.5e3
        #|bool: yes
        #|"quoted key": 'it''s'
        #|esc: "tab\there \u00e9"
        #|obj: {a: 1, b: [x, "y"], c: 'q'}
        #|...
      ),
    ),
    content=(
      #|1|[meta %YAML 1.2]
      #|2|[meta ---]
      #|3|[comment # comment]
      #|4|[property key][punctuation :] [string value] [comment # note]
      #|5|[property url][punctuation :] [string http://x.com:80/a#b]
      #|6|[property list][punctuation :]
      #|7|  [punctuation -] [string item 1]
      #|8|  [punctuation -] [variable+declaration &anchor] [string item]
      #|9|  [punctuation -] [variable *anchor]
      #|10|  [punctuation -] [property key][punctuation :] [type !!str] [number 12]
      #|11|    [property other][punctuation :] [keyword ~]
      #|12|[property num][punctuation :] [number -12.5e3]
      #|13|[property bool][punctuation :] [keyword yes]
      #|14|[property "quoted key"][punctuation :] [string 'it][escape ''][string s']
      #|15|[property esc][punctuation :] [string "tab][escape \t][string here ][escape \u00e9][string "]
      #|16|[property obj][punctuation :] [punctuation {][property a][punctuation :] [number 1][punctuation ,] [property b][punctuation :] [punctuation [][string x][punctuation ,] [string "y"][punctuation ],] [property c][punctuation :] [string 'q'][punctuation }]
      #|17|[meta ...]
      #|
    ),
  )
}

///|
test "multi-line constructs" {
  inspect(
    show(
      (
        #|lit: |
        #|  block text
        #|
        #|  # not a comment
        #|folded: >-
        #|    more
        #|- |
        #|  item text
        #|- after
        #|flow: [
        #|  one, {k: v},
        #|  two ] # done
        #|quote: "first
        #|  second" # c
        #|end: 'x
        #|  ''y'''
      ),
    ),
    content=(
      #|1|[property lit][punctuation :] [punctuation |]
      #|2|  [string block text]
      #|3|
      #|4|  [string # not a comment]
      #|5|[property folded][punctuation :] [punctuation >-]
      #|6|    [string more]
      #|7|[punctuation -] [punctuation |]
      #|8|  [string item text]
      #|9|[punctuation -] [string after]
      #|10|[property flow][punctuation :] [punctuation []
      #|11|  [string one][punctuation ,] [punctuation {][property k][punctuation :] [string v][punctuation },]
      #|12|  [string two] [punctuation ]] [comment # done]
      #|13|[property quote][punctuation :] [string "first]
      #|14|  [string second"] [comment # c]
      #|15|[property end][punctuation :] [string 'x]
      #|16|  [escape ''][string y][escape ''][string ']
      #|
    ),
  )
}

///|
test "a # inside a flow is not a comment" {
  // Only a `#` after white space starts a comment, in flows too: in
  // `[#fff, #000]` the `#000]` is a comment.
  inspect(
    show(
      (
        #|colors: [#fff,#000]
        #|name: app
      ),
    ),
    content=(
      #|1|[property colors][punctuation :] [punctuation [][string #fff][punctuation ,][string #000][punctuation ]]
      #|2|[property name][punctuation :] [string app]
      #|
    ),
  )
}

///|
test "a block scalar after an explicit value ends at its sibling" {
  inspect(
    show(
      (
        #|? key
        #|: |
        #|  block text
        #|next: 1
      ),
    ),
    content=(
      #|1|[punctuation ?] [string key]
      #|2|[punctuation :] [punctuation |]
      #|3|  [string block text]
      #|4|[property next][punctuation :] [number 1]
      #|
    ),
  )
}

///|
test "JSON-like keys take an adjacent colon" {
  inspect(
    show(
      (
        #|obj: {"a":1, "b":true}
      ),
    ),
    content=(
      #|1|[property obj][punctuation :] [punctuation {][property "a"][punctuation :][number 1][punctuation ,] [property "b"][punctuation :][keyword true][punctuation }]
      #|
    ),
  )
}
