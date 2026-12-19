///|
fn show(source : String) -> String {
  @syntax.render(source, @fcl.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|FUNCTION_BLOCK test
        #|VAR_INPUT
        #|  x : REAL;
        #|END_VAR
        #|(* comment
        #|   over two lines *)
        #|FUZZIFY x
        #|  TERM low := (0, 1) (1, .5e2) (2, 0);
        #|END_FUZZIFY
        #|DEFUZZIFY y
        #|  METHOD : COG; DEFAULT := 0; RANGE := (0 .. 10);
        #|END_DEFUZZIFY
        #|ruleblock r
        #|  RULE 1 : IF x IS low THEN y IS high; // c
        #|END_RULEBLOCK
        #|END_FUNCTION_BLOCK
      ),
    ),
    content=(
      #|1|[keyword FUNCTION_BLOCK] [type+declaration test]
      #|2|[keyword VAR_INPUT]
      #|3|  [variable+declaration x] [operator :] [type+builtin REAL][punctuation ;]
      #|4|[keyword END_VAR]
      #|5|[comment (* comment]
      #|6|[comment    over two lines *)]
      #|7|[keyword FUZZIFY] [variable x]
      #|8|  [keyword TERM] [variable+declaration low] [operator :=] [punctuation (][number 0][punctuation ,] [number 1][punctuation )] [punctuation (][number 1][punctuation ,] [number .5e2][punctuation )] [punctuation (][number 2][punctuation ,] [number 0][punctuation );]
      #|9|[keyword END_FUZZIFY]
      #|10|[keyword DEFUZZIFY] [variable y]
      #|11|  [keyword METHOD] [operator :] [variable+builtin+readonly COG][punctuation ;] [keyword DEFAULT] [operator :=] [number 0][punctuation ;] [keyword RANGE] [operator :=] [punctuation (][number 0] [operator ..] [number 10][punctuation );]
      #|12|[keyword END_DEFUZZIFY]
      #|13|[keyword ruleblock] [variable+declaration r]
      #|14|  [keyword RULE] [number 1] [operator :] [keyword IF] [variable x] [keyword IS] [variable low] [keyword THEN] [variable y] [keyword IS] [variable high][punctuation ;] [comment // c]
      #|15|[keyword END_RULEBLOCK]
      #|16|[keyword END_FUNCTION_BLOCK]
      #|
    ),
  )
}

///|
test "a range without spaces" {
  let out = show(
    (
      #|RANGE := (0..10);
    ),
  )
  assert_true(out.contains("[number 0][operator ..][number 10]"))
}
