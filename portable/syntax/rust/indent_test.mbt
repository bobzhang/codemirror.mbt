// CodeMirror 5's Rust indentation on samples harder than the golden one,
// recorded from upstream's rust.js and addon/mode/simple.js (pinned in
// .repos/codemirror5) with an indent unit of 2 and a tab size of 4. Rows
// are `empty/actual`, as in golden/indent_cm5_data_test.mbt. Where native
// answers differently, the difference is listed with its reason; see the
// README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(text : String) -> Array[String] {
  let tokenizer = mode().tokenizer()
  guard tokenizer.indentation() is Some(indentation) else { abort("none") }
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let rows = []
  let answer = (indent : @syntax.Indent) => {
    match indent {
      Column(n) => n.to_string()
      Pass => "P"
      Default => "D"
      Keep => "K"
    }
  }
  for line in @syntax.lines(text) {
    let empty = answer(state.suggest(lexical, @syntax.Target::new(""), config))
    let target = @syntax.Target::new(line)
    let actual = if target.after.length() == 0 {
      "-"
    } else {
      answer(state.suggest(lexical, target, config))
    }
    rows.push("\{empty}/\{actual}")
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens(), tab_size=4)
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
  }
  rows
}

///|
/// Native rows against upstream's, with the intended differences: line
/// number, native row and reason.
fn check_against_cm5(
  text : String,
  cm5 : Array[String],
  differences : Array[(Int32, String, String)],
) -> Unit raise {
  let native = rows(text)
  assert_eq(native.length(), cm5.length())
  let expected = cm5.copy()
  for difference in differences {
    let (line, row, _) = difference
    assert_true(expected[line - 1] != row, msg="line \{line} agrees")
    expected[line - 1] = row
  }
  for i, row in native {
    assert_eq(row, expected[i], msg="line \{i + 1}")
  }
}

///|
test "Rust indentation against CodeMirror 5" {
  let text =
    #|use std::fmt;
    #|
    #|#[derive(
    #|  Debug,
    #|  Clone,
    #|)]
    #|#[cfg_attr(feature = "serde", derive(
    #|  Serialize
    #|))]
    #|pub struct Wrapper<'a, T: fmt::Debug> {
    #|  items: Vec<Vec<T>>,
    #|  name: &'a str,
    #|}
    #|
    #|impl<'a, T> Wrapper<'a, T>
    #|where
    #|  T: fmt::Debug + Clone,
    #|{
    #|  pub fn new(name: &'a str) -> Self {
    #|    Self { items: vec![], name }
    #|  }
    #|
    #|  fn total(&self, f: impl Fn(&T) -> usize) -> usize {
    #|    self.items.iter().map(|row| {
    #|      row.iter().map(&f).sum::<usize>()
    #|    }).sum()
    #|  }
    #|
    #|  fn call(&self) {
    #|    foo(1,
    #|        2,
    #|    3);
    #|    let v = [
    #|      (1, '{'),
    #|      (2, b'['),
    #|    ];
    #|    if v.len() > 1 {
    #|      println!("{} {{", v.len());
    #|    } else {
    #|      match v[0] {
    #|        (1, _) => {}
    #|        _ => {
    #|          bar(|x| {
    #|            x + 1
    #|          });
    #|        }
    #|      }
    #|    }
    #|  }
    #|}
    #|
    #|fn strings() {
    #|  let s = "a {
    #|}
    #|  ( b";
    #|  let r = r#"raw { "#;
    #|  let t = r"(";
    #|  let c = '}';
    #|  // a comment {
    #|  /* block {
    #|     } still comment
    #|  */
    #|  x();
    #|}
    #|
    #|fn closers() {
    #|  let a = ((1,
    #|    2));
    #|  let b = vec![vec![
    #|    1,
    #|  ]];
    #|  call(x, {
    #|    y
    #|  } )
    #|  call(x, {
    #|    y
    #|  })
    #|  call(x, {
    #|    y
    #|  }
    #|  )
    #|}
    #|
    #|macro_rules! square {
    #|  ($x:expr) => {
    #|    $x * $x
    #|  };
    #|}
    #|
    #|	fn tabs() {
    #|	if x {
    #|		y();
    #|	}
    #|	}
    #|
    #|fn chain() -> Result<(), E> {
    #|  let r = items
    #|    .iter()
    #|    .filter(|x| x.ok())
    #|    .collect::<Vec<_>>();
    #|  Ok(())
    #|}
    #|}
    #|)
    #|fn after() {
    #|  1
    #|}
    #|
  check_against_cm5(
    text,
    [
      "0/0", "0/-", "0/0", "2/2", "2/2", "2/0", "0/0", "2/2", "2/0", "0/0", "2/2",
      "2/2", "2/0", "0/-", "0/0", "0/0", "0/0", "0/0", "2/2", "4/4", "4/2", "2/-",
      "2/2", "4/4", "6/6", "6/4", "4/2", "2/-", "2/2", "4/4", "6/6", "6/6", "4/4",
      "6/6", "6/6", "6/4", "4/4", "6/6", "6/4", "6/6", "8/8", "8/8", "10/10", "12/12",
      "12/10", "10/8", "8/6", "6/4", "4/2", "2/0", "0/-", "0/0", "2/2", "2/2", "2/2",
      "2/2", "2/2", "2/2", "2/2", "2/2", "P/P", "P/P", "2/2", "2/0", "0/-", "0/0",
      "2/2", "4/4", "2/2", "4/4", "4/2", "2/2", "4/4", "4/4", "2/2", "4/4", "4/2",
      "2/2", "4/4", "4/4", "4/2", "2/0", "0/-", "0/0", "2/2", "4/4", "4/2", "2/0",
      "0/-", "0/0", "6/6", "6/6", "6/6", "6/0", "0/-", "0/0", "2/2", "2/2", "2/2",
      "2/2", "2/2", "2/0", "0/0", "0/0", "0/0", "2/2", "2/0", "0/-",
    ],
    [],
  )
}

///|
test "a nested block comment that spans lines" {
  check_against_cm5(
    (
      #|fn nested() {
      #|  /* outer /* inner */
      #|     still comment */
      #|  x();
      #|}
      #|
    ),
    ["0/0", "2/2", "2/2", "2/2", "2/0", "0/-"],
    [(3, "P/P", "Rust comments nest; upstream ends this one at the first */")],
  )
}

///|
test "a comment right after an operator" {
  let differences = [
    (3, "2/2", "upstream reads +// or =/* as one operator"),
    (4, "2/0", "and so counts the bracket in the comment"),
    (5, "0/-", "as the line before"),
  ]
  check_against_cm5(
    (
      #|fn operators() {
      #|  let a = 1 +// note {
      #|  c();
      #|}
      #|
    ),
    ["0/0", "2/2", "4/4", "4/2", "2/-"],
    differences,
  )
  check_against_cm5(
    (
      #|fn operators() {
      #|  let b =/* ( */ 2;
      #|  c();
      #|}
      #|
    ),
    ["0/0", "2/2", "4/4", "4/2", "2/-"],
    differences,
  )
}

///|
test "code after an attribute on its line" {
  check_against_cm5(
    (
      #|impl A {
      #|  #[inline] fn f(a: [u8; 2],
      #|    b: u8) {
      #|    a
      #|  }
      #|}
      #|
    ),
    ["0/0", "2/2", "2/2", "6/6", "6/0", "0/0", "0/-"],
    [
      (3, "4/4", "upstream's attribute runs to the line's last ], over the ("),
      (5, "6/2", "and so its ) closes impl's {"),
      (6, "2/0", "as the line before"),
    ],
  )
}

///|
test "a raw string with a lone \"# inside" {
  check_against_cm5(
    (
      #|fn raw() {
      #|  let s = r##"a "# b"##;
      #|  t();
      #|}
      #|fn after() {
      #|  u();
      #|}
      #|
    ),
    ["0/0", "2/2", "2/2", "2/2", "2/2", "2/2", "2/2", "2/-"],
    [
      (4, "2/0", "upstream ends r##\" at \"#, and \"## opens a string"),
      (5, "0/0", "which runs to the end of the sample"),
      (7, "2/0", "as the line before"),
      (8, "0/-", "as the line before"),
    ],
  )
}
