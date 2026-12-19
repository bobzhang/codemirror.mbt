///|
fn show(source : String, tokenizer? : @syntax.Tokenizer) -> String {
  let tokenizer = tokenizer.unwrap_or(@pegjs.mode().tokenizer())
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
let grammar : String =
  #|{
  #|  const ops = { "+": (a, b) => a + b };  // "}" in a string
  #|}
  #|start "Start" = additive
  #|// comment
  #|additive = left:multiplicative "+" right:additive { return left + right; }
  #|  / [a-z\]]+ /* block */ 'x'i .
  #|primary = "(\n" e:@additive ")" &{ return `}${e}`; } {
  #|    return { v: e };
  #|  }
  #|  / !"x" $( [0-9]* )

///|
test "a grammar, its actions strings" {
  inspect(
    show(grammar),
    content=(
      #|1|[punctuation {]
      #|2|[string   const ops = { "+": (a, b) => a + b };  // "}" in a string]
      #|3|[punctuation }]
      #|4|[variable+declaration start] [string "Start"] [operator =] [variable additive]
      #|5|[comment // comment]
      #|6|[variable+declaration additive] [operator =] [attribute left][punctuation :][variable multiplicative] [string "+"] [attribute right][punctuation :][variable additive] [punctuation {][string  return left + right; ][punctuation }]
      #|7|  [operator /] [punctuation [][regexp a-z][escape \]][punctuation ]][operator +] [comment /* block */] [string 'x'i] [operator .]
      #|8|[variable+declaration primary] [operator =] [string "(][escape \n][string "] [attribute e][punctuation :][operator @][variable additive] [string ")"] [operator &][punctuation {][string  return `}${e}`; ][punctuation }] [punctuation {]
      #|9|[string     return { v: e };]
      #|10|[string   ][punctuation }]
      #|11|  [operator /] [operator !][string "x"] [operator $][punctuation (] [punctuation [][regexp 0-9][punctuation ]][operator *] [punctuation )]
      #|
    ),
  )
}

///|
/// A stand-in for JavaScript: words are keywords.
fn words() -> @syntax.Tokenizer {
  @syntax.Mode::new("words", initial=0, tokenize_line=(line, state, sink) => {
    let mut i = 0
    while i < line.length() {
      if line[i] is ('a'..<='z') {
        let start = i
        while i < line.length() && line[i] is ('a'..<='z') {
          i += 1
        }
        sink.push(start, i, @syntax.Tag::new(Keyword))
      } else {
        i += 1
      }
    }
    state + 1
  }).tokenizer()
}

///|
test "actions embed the resolved language" {
  let tokenizer = @pegjs.mode(resolve=name => {
    if name == "javascript" {
      Some(words())
    } else {
      None
    }
  }).tokenizer()
  inspect(
    show(grammar, tokenizer~),
    content=(
      #|1|[punctuation {]
      #|2|  [keyword const] [keyword ops] = { "+": ([keyword a], [keyword b]) => [keyword a] + [keyword b] };  // "}" [keyword in] [keyword a] [keyword string]
      #|3|[punctuation }]
      #|4|[variable+declaration start] [string "Start"] [operator =] [variable additive]
      #|5|[comment // comment]
      #|6|[variable+declaration additive] [operator =] [attribute left][punctuation :][variable multiplicative] [string "+"] [attribute right][punctuation :][variable additive] [punctuation {] [keyword return] [keyword left] + [keyword right]; [punctuation }]
      #|7|  [operator /] [punctuation [][regexp a-z][escape \]][punctuation ]][operator +] [comment /* block */] [string 'x'i] [operator .]
      #|8|[variable+declaration primary] [operator =] [string "(][escape \n][string "] [attribute e][punctuation :][operator @][variable additive] [string ")"] [operator &][punctuation {] [keyword return] `}${[keyword e]}`; [punctuation }] [punctuation {]
      #|9|    [keyword return] { [keyword v]: [keyword e] };
      #|10|  [punctuation }]
      #|11|  [operator /] [operator !][string "x"] [operator $][punctuation (] [punctuation [][regexp 0-9][punctuation ]][operator *] [punctuation )]
      #|
    ),
  )
}

///|
test "embedded actions survive every prefix and suffix" {
  let tokenizer = @pegjs.mode(resolve=_ => Some(words())).tokenizer()
  let lines = @syntax.lines(grammar)
  let states = tokenizer.tokenize_lines(lines[:], Abort).1
  let sink = @syntax.TokenSink::new(Abort)
  for state in states {
    for line in lines {
      for i in 0..<line.length() {
        for part in [line[:i], line[i:]] {
          let _ = tokenizer.tokenize_line(part, state, sink)
          let mut last = 0
          for token in sink.take() {
            assert_true(token.start >= last && token.end <= part.length())
            last = token.end
          }
        }
      }
    }
  }
}

///|
test "review: regexps and template interpolations in actions" {
  inspect(
    show(
      (
        #|rule = "a" { return /}/.test(text()); }
        #|tpl = "a" { return `${"`"}`; }
        #|next = "b"
      ),
    ),
    content=(
      #|1|[variable+declaration rule] [operator =] [string "a"] [punctuation {][string  return /}/.test(text()); ][punctuation }]
      #|2|[variable+declaration tpl] [operator =] [string "a"] [punctuation {][string  return `${"`"}`; ][punctuation }]
      #|3|[variable+declaration next] [operator =] [string "b"]
      #|
    ),
  )
}

///|
test "review: a Peggy import line" {
  inspect(
    show("import { a as b } from \"./other.peggy\""),
    content=(
      #|1|[keyword import] [punctuation {][string  a as b ][punctuation }] [keyword from] [string "./other.peggy"]
      #|
    ),
  )
}
