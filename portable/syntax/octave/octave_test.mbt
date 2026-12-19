///|
fn show(source : String) -> String {
  @syntax.render(source, @octave.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|% comment
        #|function [y, z] = f(x)
        #|  y = x' + [1 2]' * 3.5e2i; z = a(end)';
        #|  s = "dq\n""x"; t = 'sq''y';
        #|  %{
        #|  block %{
        #|    %{
        #|    nested
        #|    %}
        #|  %}
        #|  if x >= 0x1F && ~isnan(NaN) ... continued
        #|    disp(sprintf('%d', pi));
        #|  end
        #|endfunction
        #|bad = 'unterminated
      ),
    ),
    content=(
      #|1|[comment % comment]
      #|2|[keyword function] [punctuation [][variable y][punctuation ,] [variable z][punctuation ]] [operator =] [function+declaration f][punctuation (][variable x][punctuation )]
      #|3|  [variable y] [operator =] [variable x][operator '] [operator +] [punctuation [][number 1] [number 2][punctuation ]][operator '] [operator *] [number 3.5e2i][punctuation ;] [variable z] [operator =] [variable a][punctuation (][keyword end][punctuation )][operator '][punctuation ;]
      #|4|  [variable s] [operator =] [string "dq][escape \n""][string x"][punctuation ;] [variable t] [operator =] [string 'sq][escape ''][string y'][punctuation ;]
      #|5|[comment   %{]
      #|6|[comment   block %{]
      #|7|[comment     %{]
      #|8|[comment     nested]
      #|9|[comment     %}]
      #|10|[comment   %}]
      #|11|  [keyword if] [variable x] [operator >=] [number 0x1F] [operator &&] [operator ~][function+builtin isnan][punctuation (][number NaN][punctuation )] [comment ... continued]
      #|12|    [function+builtin disp][punctuation (][function+builtin sprintf][punctuation (][string '%d'][punctuation ,] [variable+builtin+readonly pi][punctuation ));]
      #|13|  [keyword end]
      #|14|[keyword endfunction]
      #|15|[variable bad] [operator =] [invalid 'unterminated]
      #|
    ),
  )
}

///|
test "elementwise operators after a number" {
  let out = show(
    (
      #|a = 1./x + 2.^n + 3.' + 4.5
    ),
  )
  assert_true(out.contains("[number 1][operator ./]"))
  assert_true(out.contains("[number 2][operator .^]"))
  assert_true(out.contains("[number 3][operator .']"))
  assert_true(out.contains("[number 4.5]"))
}
