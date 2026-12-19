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

///|
test "review: operators before JSX" {
  inspect(
    show("a = cond?<Foo />:<Bar />\nb = a&&<div />\nafter"),
    content=(
      #|1|[variable a] [operator =] [variable cond][operator ?][tag <Foo] [tag />][punctuation :][tag <Bar] [tag />]
      #|2|[variable b] [operator =] [variable a][operator &&][tag <div] [tag />]
      #|3|[variable after]
      #|
    ),
  )
}

///|
test "review: multi-line attribute string" {
  inspect(
    show("x = <path d=\"M 0 0\n  L 10 10\" />\nafter"),
    content=(
      #|1|[variable x] [operator =] [tag <path] [attribute d][punctuation =][string "M 0 0]
      #|2|[string   L 10 10"] [tag />]
      #|3|[variable after]
      #|
    ),
  )
}

///|
test "review: type arguments on an element" {
  inspect(
    show("const el = <Table<Row> data={rows} />;\nafter", typescript=true),
    content=(
      #|1|[keyword const] [variable+declaration el] [operator =] [tag <Table][operator <][type Row][operator >] [attribute data][punctuation ={][variable rows][punctuation }] [tag />][punctuation ;]
      #|2|[variable after]
      #|
    ),
  )
}

///|
test "review: as-type comparison in a hole" {
  inspect(
    show("x = <div>{x as number < 10}</div>\nafter", typescript=true),
    content=(
      #|1|[variable x] [operator =] [tag <div>][punctuation {][variable x] [keyword as] [type+builtin number] [operator <] [number 10][punctuation }][tag </div>]
      #|2|[variable after]
      #|
    ),
  )
}

///|
test "review: TSX generic arrows with strings and defaults" {
  inspect(
    show(
      (
        #|const f = <T extends "a">(x: T) => x;
        #|const g = <T extends any = number>(x: T) => x;
        #|after
      ),
      typescript=true,
    ),
    content=(
      #|1|[keyword const] [variable+declaration f] [operator =] [operator <][type T] [keyword extends] [string "a"][operator >][punctuation (][variable+declaration x][punctuation :] [type T][punctuation )] [operator =>] [variable x][punctuation ;]
      #|2|[keyword const] [variable+declaration g] [operator =] [operator <][type T] [keyword extends] [type+builtin any] [operator =] [type+builtin number][operator >][punctuation (][variable+declaration x][punctuation :] [type T][punctuation )] [operator =>] [variable x][punctuation ;]
      #|3|[variable after]
      #|
    ),
  )
}

///|
test "review: an unfinished function in a hole ends at its brace" {
  inspect(
    show(
      (
        #|const a = <X value={function()} />
        #|const b = <p>after</p>
      ),
    ),
    content=(
      #|1|[keyword const] [variable+declaration a] [operator =] [tag <X] [attribute value][punctuation ={][keyword function][punctuation ()}] [tag />]
      #|2|[keyword const] [variable+declaration b] [operator =] [tag <p>]after[tag </p>]
      #|
    ),
  )
}
