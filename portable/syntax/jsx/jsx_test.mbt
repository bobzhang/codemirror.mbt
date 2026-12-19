///|
fn show(source : String, typescript~ : Bool = false) -> String {
  let tokenizer = @jsx.mode(typescript~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "jsx" {
  inspect(
    show(
      (
        #|const el = (
        #|  <div className="a" onClick={() => go(<b>x</b>)}>
        #|    {/* note */} Fish &amp; chips {n > 1 ? <Even n={n} /> : <span>odd</span>}
        #|    <>
        #|      <Child.Item key='x' {...props} />
        #|    </>
        #|  </div>
        #|) / 2
      ),
    ),
    content=(
      #|1|[keyword const] [variable+declaration el] [operator =] [punctuation (]
      #|2|  [tag <div] [attribute className][punctuation =][string "a"] [attribute onClick][punctuation ={()] [operator =>] [function go][punctuation (][tag <b>]x[tag </b>][punctuation )}][tag >]
      #|3|    [punctuation {][comment /* note */][punctuation }] Fish [escape &amp;] chips [punctuation {][variable n] [operator >] [number 1] [operator ?] [tag <Even] [attribute n][punctuation ={][variable n][punctuation }] [tag />] [punctuation :] [tag <span>]odd[tag </span>][punctuation }]
      #|4|    [tag <>]
      #|5|      [tag <Child.Item] [attribute key][punctuation =][string 'x'] [punctuation {][operator ...][variable props][punctuation }] [tag />]
      #|6|    [tag </>]
      #|7|  [tag </div>]
      #|8|[punctuation )] [operator /] [number 2]
      #|
    ),
  )
}

///|
test "tsx" {
  inspect(
    show(
      (
        #|const f = <T,>(x: T): T => x, y = a < b;
        #|const g: React.FC<Props> = ({ items }: Props) => <ul>{items.map((i) => <li key={i as string} />)}</ul>;
      ),
      typescript=true,
    ),
    content=(
      #|1|[keyword const] [variable+declaration f] [operator =] [operator <][type T][punctuation ,][operator >][punctuation (][variable+declaration x][punctuation :] [type T][punctuation ):] [type T] [operator =>] [variable x][punctuation ,] [variable+declaration y] [operator =] [variable a] [operator <] [variable b][punctuation ;]
      #|2|[keyword const] [variable+declaration g][punctuation :] [type React][punctuation .][type FC][operator <][type Props][operator >] [operator =] [punctuation ({] [variable+declaration items] [punctuation }:] [type Props][punctuation )] [operator =>] [tag <ul>][punctuation {][variable items][punctuation .][function map][punctuation ((][variable+declaration i][punctuation )] [operator =>] [tag <li] [attribute key][punctuation ={][variable i] [keyword as] [type+builtin string][punctuation }] [tag />][punctuation )}][tag </ul>][punctuation ;]
      #|
    ),
  )
}
