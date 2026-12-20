// CodeMirror 5's Rust indentation on samples harder than the golden one,
// recorded from upstream's rust.js and addon/mode/simple.js (pinned in
// .repos/codemirror5) with an indent unit of 2 and a tab size of 4, against
// the rules (rules.mbt). Rows are `empty/actual`, as in
// golden/indent_cm5_data_test.mbt. Where the rules answer differently, the
// difference is listed with its reason; see the README. Rules build on the
// lines above as written, where upstream keeps a stack of bracket columns.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(text : String) -> Array[String] {
  let tokenizer = mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let done : Array[@syntax.Above] = []
  let mut lexical = tokenizer.initial
  let rows = []
  let answer = (target : StringView) => {
    let mut k = done.length()
    let above = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(done[k])
    })
    match tokenizer.indent(target, lexical, above, config) {
      Some(Column(n)) => n.to_string()
      Some(Pass) => "P"
      Some(Default) => "D"
      Some(Keep) => "K"
      None => abort("no rules")
    }
  }
  for line in @syntax.lines(text) {
    let empty = answer("")
    let target = @syntax.Target::new(line)
    let actual = if target.after.length() == 0 {
      "-"
    } else {
      answer(target.after)
    }
    rows.push("\{empty}/\{actual}")
    done.push({ text: line, from: 0, before: lexical, })
    lexical = tokenizer.tokenize_line(line, lexical, sink)
    sink.clear()
  }
  rows
}

///|
/// The rules' rows against upstream's, with the intended differences: line
/// number, the rules' row and reason.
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
  let lines = @syntax.lines(text)
  let wrong = StringBuilder()
  for i, row in native {
    if row != expected[i] {
      wrong.write_string(
        "\{i + 1}: expected \{expected[i]}, rules \{row} | \{lines[i]}\n",
      )
    }
  }
  if wrong.to_string() != "" {
    fail(wrong.to_string())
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
    [
      (17, "2/2", "rustfmt puts a where clause's bounds one level in"),
      (32, "8/8", "a closer's line builds on the line above as written"),
      (54, "P/P", "inside a string the line is kept"),
      (55, "P/P", "inside a string the line is kept"),
      (62, "P/3", "a comment's * line lines up under the comment's first line"),
      (74, "4/2", "} ) goes back to the line that opened the ("),
      (
        80, "4/2", "a } goes back to the line that opened it, not the stack's column",
      ),
      (81, "2/2", "as the line before"),
      (93, "8/4", "builds on the tab-indented lines as written"),
      (94, "4/4", "as the line before"),
      (95, "4/-", "as the line before"),
      (96, "4/4", "as the line before"),
      (98, "2/4", "a line starting with . carries on a method chain"),
      (99, "2/4", "as the line before"),
      (100, "2/4", "as the line before"),
    ],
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
  // The rules read `1 +` as unfinished, so `c();` goes one level in, as
  // upstream's does for another reason.
  check_against_cm5(
    (
      #|fn operators() {
      #|  let a = 1 +// note {
      #|  c();
      #|}
      #|
    ),
    ["0/0", "2/2", "4/4", "4/2", "2/-"],
    [
      (4, "2/0", "upstream reads +// as one operator and counts the {"),
      (5, "0/-", "as the line before"),
    ],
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
    [
      (3, "2/2", "upstream reads =/* as one operator"),
      (4, "2/0", "and so counts the ( in the comment"),
      (5, "0/-", "as the line before"),
    ],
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
      (4, "4/4", "a body goes one level in from the line that opened it"),
      (5, "4/2", "and its } goes back there"),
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
