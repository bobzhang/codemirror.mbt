///|
fn show(source : String) -> String {
  @syntax.render(source, @erlang.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|-module(foo).
        #|-export([start/0, loop/1]).
        #|-type t() :: integer().
        #|-record(rec, {a = 1, b}).
        #|-define(TIMEOUT, 1000).
        #|%% comment
        #|start() ->
        #|    Pid = spawn(fun() -> loop(0) end),
        #|    erlang:put(key, 'quoted atom'),
        #|    R = #rec{a = 2}, X = R#rec.a,
        #|    {error, "multi \"line\n
        #| string"},
        #|    N = 16#ff + 2.5e-3 + $a + $\n + ?TIMEOUT,
        #|    F = fun lists:map/2, G = 'f'/1,
        #|    A =:= B orelse A =/= B, Pid ! hi, true.
      ),
    ),
    content=(
      #|1|[meta -module][punctuation (][variable+readonly foo][punctuation ).]
      #|2|[meta -export][punctuation ([][function start][operator /][number 0][punctuation ,] [function loop][operator /][number 1][punctuation ]).]
      #|3|[meta -type] [type+declaration t][punctuation ()] [operator ::] [function integer][punctuation ().]
      #|4|[meta -record][punctuation (][type+declaration rec][punctuation ,] [punctuation {][variable+readonly a] [operator =] [number 1][punctuation ,] [variable+readonly b][punctuation }).]
      #|5|[meta -define][punctuation (][meta+declaration TIMEOUT][punctuation ,] [number 1000][punctuation ).]
      #|6|[comment %% comment]
      #|7|[function+declaration start][punctuation ()] [operator ->]
      #|8|    [variable Pid] [operator =] [function+builtin spawn][punctuation (][keyword fun][punctuation ()] [operator ->] [function loop][punctuation (][number 0][punctuation )] [keyword end][punctuation ),]
      #|9|    [meta erlang][punctuation :][function+builtin put][punctuation (][variable+readonly key][punctuation ,] [variable+readonly 'quoted atom'][punctuation ),]
      #|10|    [variable R] [operator =] [punctuation #][type rec][punctuation {][variable+readonly a] [operator =] [number 2][punctuation },] [variable X] [operator =] [variable R][punctuation #][type rec][punctuation .][property a][punctuation ,]
      #|11|    [punctuation {][variable+readonly error][punctuation ,] [string "multi ][escape \"][string line][escape \n]
      #|12|[string  string"][punctuation },]
      #|13|    [variable N] [operator =] [number 16#ff] [operator +] [number 2.5e-3] [operator +] [number $a] [operator +] [number $\n] [operator +] [meta ?TIMEOUT][punctuation ,]
      #|14|    [variable F] [operator =] [keyword fun] [meta lists][punctuation :][function map][operator /][number 2][punctuation ,] [variable G] [operator =] [function 'f'][operator /][number 1][punctuation ,]
      #|15|    [variable A] [operator =:=] [variable B] [operator orelse] [variable A] [operator =/=] [variable B][punctuation ,] [variable Pid] [operator !] [variable+readonly hi][punctuation ,] [keyword true][punctuation .]
      #|
    ),
  )
}
