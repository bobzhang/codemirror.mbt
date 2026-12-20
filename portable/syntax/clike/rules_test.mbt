// The C-like family's indentation rules on flattened programs, written the
// way the common formatters write them: re-indenting must give them back,
// and doing it again must change nothing.

///|
/// `text` re-indented, checked to stay as it is when re-indented again.
fn reindent(dialect : @clike.Dialect, text : String) -> String raise {
  let tokenizer = @clike.mode(dialect).tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let once = tokenizer.reindent(text, config)
  assert_eq(tokenizer.reindent(once, config), once)
  once
}

///|
/// Flush every line left.
fn flatten(text : String) -> String {
  let out = []
  for line in @syntax.lines(text) {
    out.push(@syntax.Target::new(line).after.to_owned())
  }
  out.join("\n")
}

///|
test "everyday C" {
  let c =
    #|#include <stdio.h>
    #|
    #|static int count = 0;
    #|
    #|/*
    #| * Adds the numbers.
    #| */
    #|int sum(const int *xs, int n) {
    #|  int total = 0;
    #|  for (int i = 0; i < n; i++) {
    #|    if (xs[i] < 0)
    #|      continue;
    #|    total += xs[i];
    #|  }
    #|  return total;
    #|}
    #|
    #|int main(int argc, char **argv) {
    #|  switch (argc) {
    #|    case 1:
    #|      puts("none");
    #|      break;
    #|    case 2: {
    #|      int n = atoi(argv[1]);
    #|      printf("%d\n", n);
    #|      break;
    #|    }
    #|    default:
    #|      fprintf(stderr,
    #|        "usage: %s\n",
    #|        argv[0]);
    #|      return 1;
    #|  }
    #|#ifdef DEBUG
    #|  puts("debug");
    #|#endif
    #|  int ok = argc > 1 &&
    #|    argv[1][0] != '-';
    #|  const char *name = ok
    #|    ? argv[1]
    #|    : "none";
    #|  do {
    #|    count++;
    #|  } while (count < 3);
    #|  if (ok) {
    #|    puts(name);
    #|  } else if (argc == 0) {
    #|    return 2;
    #|  } else
    #|    puts("?");
    #|  return 0;
    #|error:
    #|  return 1;
    #|}
  assert_eq(reindent(C, flatten(c)), c)
}

///|
test "everyday C++" {
  let cpp =
    #|#include <vector>
    #|
    #|namespace demo {
    #|
    #|template <typename T>
    #|class Box : public Base {
    #|public:
    #|  explicit Box(T value)
    #|    : value_(value) {}
    #|
    #|  T get() const {
    #|    return value_;
    #|  }
    #|
    #|private:
    #|  T value_;
    #|};
    #|
    #|}  // namespace demo
    #|
    #|int main() {
    #|  std::vector<int> v{1, 2, 3};
    #|  auto twice = [](int x) {
    #|    return x * 2;
    #|  };
    #|  for (auto &x : v)
    #|    x = twice(x);
    #|  std::cout << "size: "
    #|    << v.size()
    #|    << std::endl;
    #|  try {
    #|    throw 1;
    #|  } catch (...) {
    #|    return 1;
    #|  }
    #|}
  assert_eq(reindent(Cpp, flatten(cpp)), cpp)
}

///|
test "everyday Java" {
  let java =
    #|package demo;
    #|
    #|import java.util.List;
    #|
    #|@SuppressWarnings("unchecked")
    #|public class Shapes<T extends Comparable<T>>
    #|  implements Runnable {
    #|  private final List<String> names;
    #|
    #|  @Override
    #|  public void run() {
    #|    for (String n : names) {
    #|      System.out.println(n);
    #|    }
    #|    switch (names.size()) {
    #|      case 0:
    #|        log("none");
    #|        break;
    #|      default:
    #|        names.stream()
    #|          .map(String::trim)
    #|          .forEach(System.out::println);
    #|    }
    #|    Runnable r = () -> {
    #|      run();
    #|    };
    #|    int total = names.size() > 0
    #|      ? names.size()
    #|      : 0;
    #|  }
    #|
    #|  public int count()
    #|    throws Exception {
    #|    return names.size();
    #|  }
    #|}
  assert_eq(reindent(Java, flatten(java)), java)
}

///|
test "everyday C#" {
  let csharp =
    #|using System;
    #|
    #|namespace Demo
    #|{
    #|  public class Person
    #|  {
    #|    private int _age;
    #|
    #|    #region Properties
    #|    public int Age
    #|    {
    #|      get => _age;
    #|      set { _age = value; }
    #|    }
    #|    #endregion
    #|
    #|    public void Run(int x)
    #|    {
    #|      switch (x)
    #|      {
    #|        case 1:
    #|          break;
    #|        default:
    #|          Console.WriteLine($"{x}");
    #|          break;
    #|      }
    #|      if (x > 0)
    #|      {
    #|        x--;
    #|      }
    #|      else
    #|      {
    #|        x++;
    #|      }
    #|      var q = from c in list
    #|        where c > 1
    #|        select c;
    #|    }
    #|  }
    #|}
  assert_eq(reindent(CSharp, flatten(csharp)), csharp)
}

///|
test "everyday Kotlin" {
  let kotlin =
    #|package demo
    #|
    #|import kotlin.math.*
    #|
    #|data class Point(
    #|  val x: Int,
    #|  val y: Int,
    #|) {
    #|  fun dist(): Double =
    #|    sqrt((x * x + y * y).toDouble())
    #|}
    #|
    #|fun main(args: Array<String>) {
    #|  val total = args
    #|    .map { it.length }
    #|    .sum()
    #|  val name: String? = args.firstOrNull()
    #|  when (total) {
    #|    0 -> println("none")
    #|    1 ->
    #|      println("one")
    #|    else -> {
    #|      println("many")
    #|    }
    #|  }
    #|  if (total > 0) {
    #|    println("big")
    #|  } else {
    #|    println("small")
    #|  }
    #|  val label = name
    #|    ?: "anonymous"
    #|  listOf(1, 2).forEach { n ->
    #|    println(n)
    #|  }
    #|}
  assert_eq(reindent(Kotlin, flatten(kotlin)), kotlin)
}

///|
test "everyday Dart" {
  let dart =
    #|import 'dart:async';
    #|
    #|@immutable
    #|class Point {
    #|  final int x, y;
    #|
    #|  const Point(this.x, this.y);
    #|
    #|  int get sum => x + y;
    #|
    #|  String describe() =>
    #|    'Point($x, $y)';
    #|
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
    #|    final list = [
    #|      1,
    #|      2,
    #|    ];
    #|    final buffer = StringBuffer()
    #|      ..write('a')
    #|      ..write('b');
    #|  }
    #|}
  assert_eq(reindent(Dart, flatten(dart)), dart)
}

///|
test "everyday Scala" {
  let scala =
    #|object Main extends App {
    #|  val xs = List(1, 2, 3)
    #|  def area(r: Double): Double =
    #|    math.Pi * r * r
    #|  xs match {
    #|    case Nil => 0
    #|    case h :: t =>
    #|      println(h)
    #|      t.size
    #|  }
    #|  val ys = xs
    #|    .map(_ * 2)
    #|    .filter(_ > 2)
    #|}
    #|case class Circle(r: Double)
  assert_eq(reindent(Scala, flatten(scala)), scala)
}

///|
test "literals and directives are kept as they are" {
  // Lines inside a text block, a block comment or a macro continued with
  // `\` keep their indentation; the lines after them look past them.
  let java =
    #|class A {
    #|  String block = """
    #|      text block
    #|      """;
    #|  /* a comment
    #|        continues */
    #|  int x;
    #|}
  assert_eq(reindent(Java, java), java)
  let c =
    #|#define SWAP(a, b) \
    #|  do { \
    #|    int t = a; \
    #|  } while (0)
    #|int x;
    #|void f() {
    #|    #if X
    #|  g();
    #|      #endif
    #|}
  assert_eq(
    reindent(C, c),
    (
      #|#define SWAP(a, b) \
      #|  do { \
      #|    int t = a; \
      #|  } while (0)
      #|int x;
      #|void f() {
      #|#if X
      #|  g();
      #|#endif
      #|}
    ),
  )
}

///|
test "null checks, ternaries, linkage blocks and stringified macros" {
  let java =
    #|class A {
    #|  boolean ok = user != null &&
    #|    user.isActive();
    #|  int n = ok ?
    #|    1 :
    #|    0;
    #|}
  assert_eq(reindent(Java, flatten(java)), java)
  let cpp =
    #|extern "C" {
    #|int f();
    #|}
    #|extern "C" int g() {
    #|  return 1;
    #|}
    #|int h(int a) {
    #|  return a ?
    #|    1 :
    #|    0;
    #|}
  assert_eq(reindent(Cpp, flatten(cpp)), cpp)
  // A macro's `#x` continues the directive; it is not one itself.
  let c =
    #|#define STR(x) \
    #|  #x
    #|int y;
  assert_eq(reindent(C, c), c)
}
