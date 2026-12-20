// CodeMirror 5's C-like indentation on samples harder than the golden ones,
// recorded from upstream's clike.js (and dart.js for Dart), pinned in
// .repos/codemirror5, with an indent unit of 2 and a tab size of 4, against
// the rules (rules.mbt). Rows are `empty/actual`, as in
// golden/indent_cm5_data_test.mbt. Where the rules answer differently, the
// difference is listed with its reason; see the README. The samples are
// indented oddly in places on purpose: rules build on the lines above as
// written, where upstream counts contexts.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(dialect : @clike.Dialect, text : String) -> Array[String] {
  let tokenizer = @clike.mode(dialect).tokenizer()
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
  dialect : @clike.Dialect,
  text : String,
  cm5 : Array[String],
  differences : Array[(Int32, String, String)],
) -> Unit raise {
  let native = rows(dialect, text)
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
        "(\{i + 1}, \"\{row}\", \"\"), // expected \{expected[i]} | \{lines[i]}\n",
      )
    }
  }
  if wrong.to_string() != "" {
    fail(wrong.to_string())
  }
}

///|
test "C indentation against CodeMirror 5" {
  let text =
    #|#include <stdio.h>
    #|#define MAX(a, b) \
    #|  ((a) > (b) ? (a) : (b))
    #|static int
    #|counter = 0;
    #|struct point {
    #|  int x, y;
    #|};
    #|int main(int argc,
    #|         char **argv)
    #|{
    #|  int total = foo(1,
    #|                  2) +
    #|    bar;
    #|  if (argc > 1)
    #|    total++;
    #|  else if (argc)
    #|    total--;
    #|  else
    #|  {
    #|    total = 0;
    #|  }
    #|  switch (total) {
    #|  case 1:
    #|    puts("one");
    #|    break;
    #|  case 2: {
    #|    break;
    #|  }
    #|  default:
    #|    break;
    #|  }
    #|  for (int i = 0;
    #|       i < 3; i++) {
    #|    /* comment
    #|       continues */
    #|    printf("%d\n", i); // trailing
    #|  }
    #|  int a[] = {
    #|    1, 2,
    #|    3
    #|  };
    #|  char *s = "a string \
    #|continued";
    #|  do {
    #|    total++;
    #|  } while (total < 10);
    #|  return total
    #|    + 1;
    #|}
    #|enum color { RED, GREEN,
    #|             BLUE };
    #|unsigned long
    #|hash(const char *s);
  check_against_cm5(
    C,
    text,
    [
      "0/0", "0/0", "P/P", "0/0", "P/P", "0/0", "2/2", "2/0", "0/0", "9/9", "2/0",
      "2/2", "18/18", "4/4", "2/2", "4/4", "2/2", "4/4", "2/2", "4/2", "4/4", "4/2",
      "2/2", "6/4", "6/6", "6/6", "6/4", "4/4", "4/2", "6/4", "6/6", "6/2", "2/2",
      "7/7", "4/4", "P/P", "4/4", "4/2", "2/2", "4/4", "4/4", "6/4", "2/2", "P/P",
      "2/2", "4/4", "4/2", "2/2", "4/4", "2/0", "0/0", "12/12", "0/0", "P/P",
    ],
    [
      (
        3, "K/K", "a line continuing a directive after `\\` keeps its indentation",
      ),
      (5, "0/0", "a top-level line after a type is a statement, not left alone"),
      (10, "2/2", "arguments go one level in, not aligned after the `(`"),
      (
        11, "0/0", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (13, "4/4", "arguments go one level in, not aligned after the `(`"),
      (
        24, "4/4", "an empty line after `switch (…) {` goes where a label goes",
      ),
      (
        25, "4/4", "the sample's `case` sits at the `switch`'s level; its body goes one level in from it",
      ),
      (
        26, "4/4", "the sample's `case` sits at the `switch`'s level; its body goes one level in from it",
      ),
      (27, "4/4", "an empty line stays at the level of the case body above it"),
      (
        30, "2/4", "after a `case` block, an empty line goes to the label's level",
      ),
      (
        31, "4/4", "the sample's `default:` sits at the `switch`'s level; its body goes one level in from it",
      ),
      (32, "4/2", "an empty line stays at the level of the case body above it"),
      (34, "4/4", "arguments go one level in, not aligned after the `(`"),
      (
        42, "4/2", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        49, "2/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        52, "2/2", "an enum's entries go one level in, not aligned after the `{`",
      ),
      (
        54, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
    ],
  )
}

///|
test "C++ indentation against CodeMirror 5" {
  let text =
    #|#include <vector>
    #|namespace demo {
    #|class Box : public Base {
    #|public:
    #|  explicit Box(int v)
    #|    : value(v), other(0) {}
    #|  template <typename T>
    #|  T get() const {
    #|    return static_cast<T>(value);
    #|  }
    #|  ~Box() override;
    #|private:
    #|  int value;
    #|};
    #|std::vector<int>
    #|make();
    #|auto lambda = [](int x) {
    #|  return x * 2;
    #|};
    #|}  // namespace demo
    #|template <typename T>
    #|struct Pair {
    #|  T first;
    #|};
    #|int main() {
    #|  try {
    #|    throw 1;
    #|  } catch (...) {
    #|    std::cout << "caught"
    #|              << std::endl;
    #|  }
    #|  auto raw = R"(raw
    #|string)";
    #|  int n = 1'000;
    #|  return 0;
    #|}
  check_against_cm5(
    Cpp,
    text,
    [
      "0/0", "0/0", "2/2", "2/2", "2/2", "4/4", "2/2", "2/2", "4/4", "4/2", "2/2",
      "2/2", "2/2", "2/0", "2/2", "P/P", "2/2", "2/2", "2/0", "2/0", "0/0", "0/0",
      "2/2", "2/0", "0/0", "2/2", "4/4", "4/2", "4/4", "6/6", "4/2", "2/2", "P/P",
      "2/2", "2/2", "2/0",
    ],
    [
      (
        3, "0/0", "a `namespace` block is not indented, as clang-format writes it",
      ),
      (
        4, "2/0", "access labels sit at their class's level, as clang-format writes them",
      ),
      (
        6, "2/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        12, "2/0", "access labels sit at their class's level, as clang-format writes them",
      ),
      (
        15, "0/0", "a `namespace` block is not indented, as clang-format writes it",
      ),
      (
        16, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (
        17, "0/0", "a `namespace` block is not indented, as clang-format writes it",
      ),
      (
        20, "0/0", "a `namespace` block is not indented, as clang-format writes it",
      ),
      (
        30, "4/6", "an empty line may start a new statement; rules continue one only after an operator",
      ),
    ],
  )
}

///|
test "Java indentation against CodeMirror 5" {
  let text =
    #|package demo;
    #|import java.util.List;
    #|@SuppressWarnings("unchecked")
    #|public class Shapes<T extends Comparable<T>>
    #|    implements Runnable {
    #|  @Override
    #|  public void run() {
    #|    List<String> names = List.of("a",
    #|        "b");
    #|    for (String n : names) {
    #|      System.out.println(n);
    #|    }
    #|    switch (names.size()) {
    #|      case 0:
    #|        break;
    #|      default:
    #|        names.stream()
    #|            .map(String::trim)
    #|            .forEach(System.out::println);
    #|    }
    #|    String block = """
    #|        text block
    #|        """;
    #|    Runnable r = () -> {
    #|      run();
    #|    };
    #|    int[] values = new int[] {
    #|      1, 2
    #|    };
    #|  }
    #|  private int count
    #|      = 0;
    #|  public @interface Marker {}
    #|}
  check_against_cm5(
    Java,
    text,
    [
      "0/0", "0/0", "0/0", "0/0", "P/P", "2/2", "2/2", "4/4", "33/33", "4/4", "6/6",
      "6/4", "4/4", "8/6", "8/8", "8/6", "8/8", "10/10", "10/10", "8/4", "4/4", "P/P",
      "P/P", "4/4", "6/6", "6/4", "4/4", "6/6", "8/6", "4/2", "2/2", "4/4", "2/2",
      "2/0",
    ],
    [
      (5, "0/2", "`implements` continues the class's header one level in"),
      (9, "6/6", "arguments go one level in, not aligned after the `(`"),
      (
        14, "6/6", "an empty line after `switch (…) {` goes where a label goes",
      ),
      (
        18, "8/10", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        19, "8/10", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        29, "6/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        32, "2/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
    ],
  )
}

///|
test "C edge cases against CodeMirror 5" {
  let text =
    #|#if defined(X) /* note */
    #|#define LONG(a) \
    #|
    #|  a + 1
    #|int
    #|
    #|value;
    #|	int tabbed(int a,
    #|	           int b) {
    #|	return a;
    #|}
    #|void f() {
    #|  foo(a, // comment
    #|      b);
    #|  x = { 1,
    #|    2 };
    #|  bar(
    #|    1,
    #|    2
    #|  );
    #|  if (a) {
    #|    b;
    #|  } else {
    #|    c;
    #|  }
    #|  label:
    #|  y = a ? b
    #|    : c;
    #|  defaults = 1;
    #|  unfinished
    #|}
    #|/* lead */ #pragma once
    #|int x = 1; # not a directive
    #|char *
    #|name;
    #|int arr[]
    #|= {1};
    #|x->y
    #|a - >
    #|Map<K, V>
    #|f();
    #|}
    #|stray)
    #|int z;
    #|int /* c */
    #|next;
    #|int // c
    #|more;
    #|unsigned x = 0x, y = 1.e5, z = .5, w = 1'000;
    #|int été
    #|next2;
  check_against_cm5(
    C,
    text,
    [
      "0/0", "0/0", "P/-", "P/P", "0/0", "P/-", "P/P", "0/0", "15/15", "6/6", "6/4",
      "0/0", "2/2", "6/6", "2/2", "7/7", "2/2", "4/4", "4/4", "4/2", "2/2", "4/4",
      "4/2", "4/4", "4/2", "2/2", "2/2", "4/4", "2/2", "2/2", "4/2", "0/0", "0/0",
      "P/P", "P/P", "0/0", "P/P", "0/0", "P/P", "2/2", "2/2", "0/0", "0/0", "2/2",
      "0/0", "2/2", "0/0", "2/2", "0/0", "2/2", "P/P",
    ],
    [
      (
        3, "K/-", "a line continuing a directive after `\\` keeps its indentation",
      ),
      (4, "0/0", "an empty line ends a directive's continuation"),
      (
        5, "2/2", "the line before it is indented by 2; rules follow it as written",
      ),
      (6, "0/-", "a top-level line after a type is a statement, not left alone"),
      (7, "0/0", "a top-level line after a type is a statement, not left alone"),
      (9, "6/6", "arguments go one level in, not aligned after the `(`"),
      (
        11, "4/4", "the line before it is indented by a tab; rules follow it as written",
      ),
      (
        12, "4/4", "the function before it is indented by a tab; rules follow it as written",
      ),
      (14, "4/4", "arguments go one level in, not aligned after the `(`"),
      (
        16, "4/4", "an initializer's entries go one level in, not aligned after the `{`",
      ),
      (
        26, "2/0", "a `goto` label goes to column 0, as in the Linux kernel's style",
      ),
      (
        28, "2/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        31, "2/0", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        34, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (
        35, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (37, "0/2", "a continued statement goes one level in"),
      (
        39, "0/0", "a top-level line after a name is a statement, not left alone",
      ),
      (40, "0/0", "a type argument's `>` does not continue a statement"),
      (
        41, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (
        44, "0/0", "an empty line may start a new statement; rules continue one only after an operator",
      ),
      (
        46, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (
        48, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
      (
        50, "0/0", "upstream reads the C23 number `1'000` as `1` and an unterminated character, which swallows the `;`",
      ),
      (
        51, "0/0", "a top-level line after a type is a statement, not left alone",
      ),
    ],
  )
}

///|
test "C# indentation against CodeMirror 5" {
  let text =
    #|using System;
    #|namespace Demo
    #|{
    #|    [Serializable]
    #|    public class Person
    #|    {
    #|        #region Fields
    #|        private int _age;
    #|        #endregion
    #|        public string Name { get; set; }
    #|        public int Age
    #|        {
    #|            get => _age;
    #|            set { _age = value; }
    #|        }
    #|        public void Run(int x)
    #|        {
    #|            switch (x)
    #|            {
    #|                case 1:
    #|                    break;
    #|                default:
    #|                    Console.WriteLine($"{x}");
    #|                    break;
    #|            }
    #|            var s = @"multi
    #|line";
    #|            var list = new List<int> {
    #|                1, 2,
    #|            };
    #|            var q = from c in list
    #|                    where c > 1
    #|                    select c;
    #|        }
    #|    }
    #|}
  check_against_cm5(
    CSharp,
    text,
    [
      "0/0", "0/0", "2/0", "2/2", "P/P", "6/4", "6/6", "10/10", "6/6", "10/10", "6/6",
      "10/8", "10/10", "10/10", "10/8", "6/6", "10/8", "10/10", "14/12", "16/14",
      "16/16", "16/14", "16/16", "16/16", "16/12", "10/10", "P/P", "10/10", "14/14",
      "14/12", "10/10", "14/14", "14/14", "10/8", "6/4", "2/0",
    ],
    [
      (
        3, "0/0", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        5, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        6, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        8, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        9, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        10, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        11, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        12, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        14, "12/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        15, "12/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        16, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        17, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        19, "12/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        20, "14/14", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        21, "18/18", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        22, "20/14", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        23, "18/18", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        24, "20/20", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        25, "20/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        26, "12/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        28, "12/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        30, "16/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        31, "12/12", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        32, "12/14", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        33, "12/14", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        34, "12/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        35, "8/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        36, "4/0", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
    ],
  )
}

///|
test "Kotlin indentation against CodeMirror 5" {
  let text =
    #|package demo
    #|import kotlin.math.*
    #|data class Point(val x: Int,
    #|                 val y: Int)
    #|fun main(args: Array<String>) {
    #|    val total = args
    #|        .map { it.length }
    #|        .sum()
    #|    val s = """
    #|        raw ${total}
    #|    """
    #|    if (total > 0) {
    #|        println("big")
    #|    } else {
    #|        println("small")
    #|    }
    #|    when (total) {
    #|        1 -> println("one")
    #|        else -> {
    #|            println("other")
    #|        }
    #|    }
    #|    val sum = 1 +
    #|        2
    #|    listOf(1, 2).forEach {
    #|        println(it)
    #|    }
    #|    run {
    #|    }
    #|}
  check_against_cm5(
    Kotlin,
    text,
    [
      "0/0", "0/0", "0/0", "17/17", "0/0", "2/2", "2/4", "8/4", "8/2", "P/P", "P/P",
      "2/2", "6/6", "8/4", "6/6", "8/4", "4/2", "6/6", "8/6", "10/10", "12/8", "8/4",
      "4/2", "2/2", "2/2", "6/6", "8/4", "4/2", "6/4", "4/0",
    ],
    [
      (4, "2/2", "arguments go one level in, not aligned after the `(`"),
      (
        7, "4/6", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        8, "4/6", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        9, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        12, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        17, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        19, "8/8", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        23, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        24, "6/6", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        25, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        28, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
    ],
  )
}

///|
test "Scala indentation against CodeMirror 5" {
  let text =
    #|package demo
    #|object Main extends App {
    #|  val xs = List(1, 2, 3)
    #|  xs.foreach { x =>
    #|    println(x)
    #|  }
    #|  xs.map { case n =>
    #|    n * 2
    #|  }
    #|  def area(r: Double): Double =
    #|    math.Pi * r * r
    #|  val s = """multi
    #|  line"""
    #|  xs match {
    #|    case Nil => 0
    #|    case h :: t =>
    #|      h
    #|  }
    #|  val f = (a: Int) => {
    #|    a + 1
    #|  }
    #|}
  check_against_cm5(
    Scala,
    text,
    [
      "0/0", "0/0", "2/2", "2/2", "4/4", "4/2", "2/2", "4/4", "4/2", "2/2", "2/2",
      "2/2", "P/P", "2/2", "4/4", "4/4", "4/4", "4/2", "2/2", "4/4", "4/2", "2/0",
    ],
    [
      (
        11, "4/4", "a definition's body after `=` goes one level in, as scalafmt writes it",
      ),
      (
        17, "6/6", "a `case`'s body after `=>` goes one level in, as scalafmt writes it",
      ),
      (18, "6/2", "an empty line stays at the level of the case body above it"),
    ],
  )
}

///|
test "Objective-C indentation against CodeMirror 5" {
  let text =
    #|#import <Foundation/Foundation.h>
    #|@interface Person : NSObject
    #|@property (nonatomic, copy) NSString *name;
    #|- (instancetype)initWithName:(NSString *)name;
    #|@end
    #|@implementation Person
    #|- (instancetype)initWithName:(NSString *)name {
    #|  self = [super init];
    #|  if (self) {
    #|    _name = [name copy];
    #|  }
    #|  return self;
    #|}
    #|- (void)greet {
    #|  [self.items enumerateObjectsUsingBlock:^(id obj,
    #|                                           NSUInteger idx,
    #|                                           BOOL *stop) {
    #|    NSLog(@"%@", obj);
    #|  }];
    #|  @try {
    #|    [self fail];
    #|  } @catch (NSException *e) {
    #|    NSLog(@"caught");
    #|  }
    #|}
    #|@end
  check_against_cm5(
    ObjectiveC,
    text,
    [
      "0/0", "0/0", "P/P", "0/0", "0/0", "0/0", "0/0", "2/2", "2/2", "4/4", "4/2",
      "2/2", "2/0", "0/0", "2/2", "43/43", "43/43", "4/4", "4/2", "2/2", "4/4", "4/2",
      "4/4", "4/2", "2/0", "0/0",
    ],
    [
      (3, "0/0", "a line after `@interface` is a statement, not left alone"),
      (16, "4/4", "arguments go one level in, not aligned after the `(`"),
    ],
  )
}

///|
test "Dart indentation against CodeMirror 5" {
  let text =
    #|import 'dart:async';
    #|@immutable
    #|class Point {
    #|  final int x, y;
    #|  const Point(this.x,
    #|      this.y);
    #|  String toString() => 'Point($x, ${y + 1})';
    #|  Future<void> run() async {
    #|    for (var i = 0; i < 3; i++) {
    #|      print(i);
    #|    }
    #|    switch (x) {
    #|      case 0:
    #|        break;
    #|      default:
    #|        print('$x');
    #|    }
    #|    var list = [
    #|      1,
    #|      2,
    #|    ];
    #|    var raw = r'raw $x';
    #|  }
    #|}
  check_against_cm5(
    Dart,
    text,
    [
      "0/0", "0/0", "0/0", "2/2", "2/2", "14/14", "2/2", "2/2", "4/4", "6/6", "6/4",
      "4/4", "8/6", "8/8", "8/6", "8/8", "8/4", "4/4", "6/6", "6/6", "6/4", "4/4",
      "4/2", "2/0",
    ],
    [
      (6, "4/4", "arguments go one level in, not aligned after the `(`"),
      (
        13, "6/6", "an empty line after `switch (…) {` goes where a label goes",
      ),
    ],
  )
}

///|
test "GLSL indentation against CodeMirror 5" {
  let text =
    #|#version 330
    #|uniform mat4 mvp;
    #|in vec3 position;
    #|void main()
    #|{
    #|  vec4 p = mvp *
    #|    vec4(position, 1.0);
    #|  if (p.x > 0.0)
    #|    p.x = 0.0;
    #|  for (int i = 0; i < 4; i++) {
    #|    p.y += float(i);
    #|  }
    #|  gl_Position = p;
    #|}
  check_against_cm5(
    Glsl,
    text,
    [
      "0/0", "0/0", "0/0", "0/0", "2/0", "2/2", "4/4", "2/2", "4/4", "2/2", "4/4",
      "4/2", "2/2", "2/0",
    ],
    [
      (
        5, "0/0", "an empty line may start a new statement; rules continue one only after an operator",
      ),
    ],
  )
}

///|
test "nesC indentation against CodeMirror 5" {
  let text =
    #|module BlinkC {
    #|  uses interface Timer<TMilli>;
    #|  uses interface Leds;
    #|}
    #|implementation {
    #|  event void Boot.booted() {
    #|    call Timer.startPeriodic(250);
    #|  }
    #|  event void Timer.fired() {
    #|    call Leds.led0Toggle();
    #|  }
    #|}
  check_against_cm5(
    NesC,
    text,
    [
      "0/0", "2/2", "2/2", "2/0", "0/0", "2/2", "4/4", "4/2", "2/2", "4/4", "4/2",
      "2/0",
    ],
    [],
  )
}

///|
test "Squirrel indentation against CodeMirror 5" {
  let text =
    #|class Foo extends Bar {
    #|  constructor(a) {
    #|    base.constructor(a);
    #|  }
    #|  function run(x) {
    #|    if (x > 0)
    #|      return x;
    #|    foreach (i, v in list) {
    #|      print(v);
    #|    }
    #|    local t = {
    #|      a = 1,
    #|      b = 2
    #|    };
    #|  }
    #|}
    #|# a comment
    #|local f = function(x) {
    #|  return x;
    #|}
  check_against_cm5(
    Squirrel,
    text,
    [
      "0/0", "2/2", "4/4", "4/2", "2/2", "4/4", "6/6", "4/4", "6/6", "6/4", "4/4",
      "6/6", "6/6", "8/6", "4/2", "2/0", "0/0", "0/0", "2/2", "2/0",
    ],
    [
      (
        14, "6/4", "an empty line may start a new statement; rules continue one only after an operator",
      ),
    ],
  )
}

///|
test "Ceylon indentation against CodeMirror 5" {
  let text =
    #|import ceylon.collection { HashMap }
    #|shared class Counter(Integer start)
    #|        satisfies Comparable<Counter> {
    #|    variable Integer count = start;
    #|    shared void increment() {
    #|        count++;
    #|    }
    #|    shared actual Comparison compare(Counter other)
    #|            => count <=> other.count;
    #|}
    #|shared void run() {
    #|    value names = ["a", "b"];
    #|    for (name in names) {
    #|        print("Hello, ``name``!");
    #|    }
    #|    switch (names.size)
    #|    case (0) {
    #|        print("none");
    #|    }
    #|    else {
    #|        print("some");
    #|    }
    #|}
  check_against_cm5(
    Ceylon,
    text,
    [
      "0/0", "0/0", "2/2", "2/2", "2/2", "6/6", "6/4", "2/2", "6/6", "2/0", "0/0",
      "2/2", "2/2", "6/6", "6/4", "2/2", "6/6", "6/6", "6/4", "2/2", "6/6", "6/4",
      "2/0",
    ],
    [
      (3, "0/2", "`satisfies` continues the class's header one level in"),
      (
        5, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        7, "8/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        8, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        9, "4/6", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        10, "4/0", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        13, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        15, "8/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        16, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (17, "4/4", "Ceylon's `case` lines up with its `switch`"),
      (
        19, "8/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        20, "4/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        22, "8/4", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
      (
        23, "4/0", "the sample indents by 4 columns; rules follow the lines above as written",
      ),
    ],
  )
}

///|
test "C whitespace-only lines against CodeMirror 5" {
  // Upstream tokenizes a line of spaces but never an empty one; a
  // declaration's type before them still continues past them.
  check_against_cm5(
    C,
    "int\n  \nvalue;\nlong /* c */ \ntail;\nvoid f() {\n  \t\n  x;\n}",
    ["0/0", "P/-", "P/P", "0/0", "P/P", "0/0", "2/-", "2/2", "2/0"],
    [
      (2, "0/-", "a top-level line after a type is a statement, not left alone"),
      (3, "0/0", "a top-level line after a type is a statement, not left alone"),
      (5, "0/0", "a top-level line after a type is a statement, not left alone"),
    ],
  )
}

///|
test "Dart interpolation across lines against CodeMirror 5" {
  let text =
    #|void main() {
    #|  var s = 'a ${b +
    #|      c} d';
    #|  var t = 1;
    #|}
  check_against_cm5(Dart, text, ["0/0", "2/2", "4/4", "2/2", "2/0"], [
    (
      4, "0/0", "the lexer ends a single-quoted string at the line end, so the interpolation's `}` closed the block",
    ),
  ])
}
