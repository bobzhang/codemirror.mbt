// CodeMirror 5's C-like indentation on samples harder than the golden ones,
// recorded from upstream's clike.js (and dart.js for Dart), pinned in
// .repos/codemirror5, with an indent unit of 2 and a tab size of 4. Rows
// are `empty/actual`, as in golden/indent_cm5_data_test.mbt. Where native
// answers differently, the difference is listed with its reason; see the
// README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(dialect : @clike.Dialect, text : String) -> Array[String] {
  let tokenizer = @clike.mode(dialect).tokenizer()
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
  for i, row in native {
    assert_eq(
      row,
      expected[i],
      msg="line \{i + 1}: native \{row}, expected \{expected[i]}",
    )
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
    [],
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
    [],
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
    [],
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
        50, "0/0", "upstream reads the C23 number `1'000` as `1` and an unterminated character, which swallows the `;`",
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
    [],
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
    [],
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
    [],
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
    [],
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
    [],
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
    [],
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
    [],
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
    [],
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
    [],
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
      5, "0/0", "the lexer ends a single-quoted string at the line end, so the interpolation's `}` closed the block",
    ),
  ])
}
