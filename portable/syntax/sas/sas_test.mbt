///|
fn show(source : String) -> String {
  @syntax.render(source, @sas.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|/* block
        #|comment */
        #|* line comment
        #|  continued;
        #|data work.out(keep=x y);
        #|  set in.data;
        #|  x = 1.5e3; y = 'it''s'; d = '01jan2020'd;
        #|  if x gt 0 then put x;
        #|  else do; z = sum(x, y); end;
        #|  format d date9. s $char10.;
        #|run;
        #|proc print data=work.out noobs;
        #|run;
        #|%macro foo(a);
        #|  %let b = &a;
        #|  %put &b..txt;
        #|%mend;
        #|libname x 'path';
        #|title "multi
        #|line";
      ),
    ),
    content=(
      #|1|[comment /* block]
      #|2|[comment comment */]
      #|3|[comment * line comment]
      #|4|[comment   continued;]
      #|5|[keyword data] [variable+declaration work][punctuation .][variable+declaration out][punctuation (][attribute keep][operator =][variable x] [variable y][punctuation );]
      #|6|  [keyword set] [variable in][punctuation .][variable data][punctuation ;]
      #|7|  [variable x] [operator =] [number 1.5e3][punctuation ;] [variable y] [operator =] [string 'it][escape ''][string s'][punctuation ;] [variable d] [operator =] [string '01jan2020'd][punctuation ;]
      #|8|  [keyword if] [variable x] [operator gt] [number 0] [keyword then] [keyword put] [variable x][punctuation ;]
      #|9|  [keyword else] [keyword do][punctuation ;] [variable z] [operator =] [function sum][punctuation (][variable x][punctuation ,] [variable y][punctuation );] [keyword end][punctuation ;]
      #|10|  [keyword format] [variable d] [type date9.] [variable s] [type $char10.][punctuation ;]
      #|11|[keyword run][punctuation ;]
      #|12|[keyword proc] [function+builtin print] [attribute data][operator =][variable work][punctuation .][variable out] [variable noobs][punctuation ;]
      #|13|[keyword run][punctuation ;]
      #|14|[keyword %macro] [function+declaration foo][punctuation (][variable a][punctuation );]
      #|15|  [keyword %let] [variable+declaration b] [operator =] [variable &a][punctuation ;]
      #|16|  [keyword %put] [variable &b.][punctuation .][variable txt][punctuation ;]
      #|17|[keyword %mend][punctuation ;]
      #|18|[keyword libname] [variable x] [string 'path'][punctuation ;]
      #|19|[keyword title] [string "multi]
      #|20|[string line"][punctuation ;]
      #|
    ),
  )
}

///|
test "/*/ opens a comment rather than closing it" {
  let out = show("/*/\n  x = 1;\n*/\ny = 2;")
  assert_true(out.contains("2|[comment   x = 1;]"), msg=out)
  assert_true(out.contains("4|[variable y]"), msg=out)
}

///|
test "** starts a comment statement" {
  let out = show("*** Section 1 ***;\n** multi-line\n  comment;\nx = 1;")
  assert_true(out.contains("1|[comment *** Section 1 ***;]"), msg=out)
  assert_true(out.contains("3|[comment   comment;]"), msg=out)
  assert_true(out.contains("4|[variable x]"), msg=out)
}

///|
test "statement context carries across lines" {
  let out = show("proc print\n  data=work.out;\ndata\n  work.out;")
  assert_true(out.contains("2|  [attribute data]"), msg=out)
  assert_true(out.contains("4|  [variable+declaration work]"), msg=out)
}
