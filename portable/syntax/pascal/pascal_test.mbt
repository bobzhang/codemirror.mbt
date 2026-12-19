///|
fn show(source : String) -> String {
  @syntax.render(source, @pascal.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|program Hello;
        #|{$mode objfpc}{ brace
        #|  comment }
        #|uses SysUtils, Classes;
        #|type
        #|  TPoint = record
        #|    X, Y: Integer;
        #|  end;
        #|const
        #|  Max = $FF; Mask = %1010 + &17;
        #|var
        #|  x: Integer = 3;
        #|  s: String;
        #|procedure TFoo.Bar(a: Double; var b: Boolean);
        #|begin
        #|  x := 12.5e3 + Ord('it''s'[1]) div 2;
        #|  s := 'line'#13#10; (* paren
        #|  comment *) WriteLn(s, nil, True, Self.Name);
        #|  if (x <> 0) and not b then Exit;
        #|end.
      ),
    ),
    content=(
      #|1|[keyword program] [variable+declaration Hello][punctuation ;]
      #|2|[meta {$mode objfpc}][comment { brace]
      #|3|[comment   comment }]
      #|4|[keyword uses] [variable SysUtils][punctuation ,] [variable Classes][punctuation ;]
      #|5|[keyword type]
      #|6|  [type+declaration TPoint] [operator =] [keyword record]
      #|7|    [property+declaration X][punctuation ,] [property+declaration Y][punctuation :] [type+builtin Integer][punctuation ;]
      #|8|  [keyword end][punctuation ;]
      #|9|[keyword const]
      #|10|  [variable+declaration+readonly Max] [operator =] [number $FF][punctuation ;] [variable+declaration+readonly Mask] [operator =] [number %1010] [operator +] [number &17][punctuation ;]
      #|11|[keyword var]
      #|12|  [variable+declaration x][punctuation :] [type+builtin Integer] [operator =] [number 3][punctuation ;]
      #|13|  [variable+declaration s][punctuation :] [keyword String][punctuation ;]
      #|14|[keyword procedure] [type TFoo][punctuation .][function+declaration Bar][punctuation (][variable+declaration a][punctuation :] [type+builtin Double][punctuation ;] [keyword var] [variable+declaration b][punctuation :] [type+builtin Boolean][punctuation );]
      #|15|[keyword begin]
      #|16|  [variable x] [operator :=] [number 12.5e3] [operator +] [function+builtin Ord][punctuation (][string 'it][escape ''][string s'][punctuation [][number 1][punctuation ])] [operator div] [number 2][punctuation ;]
      #|17|  [variable s] [operator :=] [string 'line'#13#10][punctuation ;] [comment (* paren]
      #|18|[comment   comment *)] [function+builtin WriteLn][punctuation (][variable s][punctuation ,] [keyword nil][punctuation ,] [variable+builtin+readonly True][punctuation ,] [variable+builtin Self][punctuation .][property Name][punctuation );]
      #|19|  [keyword if] [punctuation (][variable x] [operator <>] [number 0][punctuation )] [operator and] [operator not] [variable b] [keyword then] [function+builtin Exit][punctuation ;]
      #|20|[keyword end][punctuation .]
      #|
    ),
  )
}
