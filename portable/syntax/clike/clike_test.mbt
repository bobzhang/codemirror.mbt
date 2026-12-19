///|
fn show(dialect : @clike.Dialect, source : String) -> String {
  @syntax.render(source, @clike.mode(dialect).tokenizer().tokenize(source)[:])
}

///|
test "c" {
  inspect(
    show(
      @clike.C,
      (
        #|/* Block comment
        #|   spanning lines */
        #|#include <stdio.h>
        #|#define MAX(a, b) ((a) > (b) ? (a) : (b))
        #|// line comment
        #|typedef struct point { int x; float y; } point_t;
        #|static const char *name = "hello\n\"world\"";
        #|unsigned long n = 0x1Fu + 017 + 3.5e-2f + 'c' + '\n';
        #|int main(int argc, char **argv) {
        #|  for (int i = 0; i < argc; ++i) {
        #|    if (argv[i] == NULL) break;
        #|    printf("%d: %s\n", i, argv[i]);
        #|  }
        #|  switch (argc) { case 1: return 0; default: goto end; }
        #|end:
        #|  return sizeof(point_t) >> 1;
        #|}
        #|char *unterminated = "oops
      ),
    ),
    content=(
      #|1|[comment /* Block comment]
      #|2|[comment    spanning lines */]
      #|3|[meta #include] [string <stdio.h>]
      #|4|[meta #define] [function+declaration MAX][punctuation (][variable a][punctuation ,] [variable b][punctuation )] [punctuation ((][variable a][punctuation )] [operator >] [punctuation (][variable b][punctuation )] [operator ?] [punctuation (][variable a][punctuation )] [punctuation :] [punctuation (][variable b][punctuation ))]
      #|5|[comment // line comment]
      #|6|[keyword typedef] [keyword struct] [type+declaration point] [punctuation {] [type+builtin int] [variable+declaration x][punctuation ;] [type+builtin float] [variable+declaration y][punctuation ;] [punctuation }] [type point_t][punctuation ;]
      #|7|[keyword static] [keyword const] [type+builtin char] [operator *][variable+declaration name] [operator =] [string "hello][escape \n\"][string world][escape \"][string "][punctuation ;]
      #|8|[type+builtin unsigned] [type+builtin long] [variable+declaration n] [operator =] [number 0x1Fu] [operator +] [number 017] [operator +] [number 3.5e-2f] [operator +] [string 'c'] [operator +] [string '][escape \n][string '][punctuation ;]
      #|9|[type+builtin int] [function+declaration main][punctuation (][type+builtin int] [variable+declaration argc][punctuation ,] [type+builtin char] [operator **][variable+declaration argv][punctuation )] [punctuation {]
      #|10|  [keyword for] [punctuation (][type+builtin int] [variable+declaration i] [operator =] [number 0][punctuation ;] [variable i] [operator <] [variable argc][punctuation ;] [operator ++][variable i][punctuation )] [punctuation {]
      #|11|    [keyword if] [punctuation (][variable argv][punctuation [][variable i][punctuation ]] [operator ==] [variable+builtin+readonly NULL][punctuation )] [keyword break][punctuation ;]
      #|12|    [function printf][punctuation (][string "%d: %s][escape \n][string "][punctuation ,] [variable i][punctuation ,] [variable argv][punctuation [][variable i][punctuation ]);]
      #|13|  [punctuation }]
      #|14|  [keyword switch] [punctuation (][variable argc][punctuation )] [punctuation {] [keyword case] [number 1][punctuation :] [keyword return] [number 0][punctuation ;] [keyword default][punctuation :] [keyword goto] [variable end][punctuation ;] [punctuation }]
      #|15|[variable end][punctuation :]
      #|16|  [keyword return] [keyword sizeof][punctuation (][type point_t][punctuation )] [operator >>] [number 1][punctuation ;]
      #|17|[punctuation }]
      #|18|[type+builtin char] [operator *][variable+declaration unterminated] [operator =] [string "oops]
      #|
    ),
  )
}

///|
test "cpp" {
  inspect(
    show(
      @clike.Cpp,
      (
        #|// C++ sample
        #|#include <vector>
        #|namespace demo {
        #|template <typename T, std::size_t N = 4>
        #|class Box final : public Base<T> {
        #|public:
        #|  explicit Box(T v) noexcept : value_{std::move(v)} {}
        #|  virtual ~Box() override = default;
        #|  constexpr auto get() const -> const T& { return value_; }
        #|  static_assert(sizeof(T) > 0, "size");
        #|private:
        #|  T value_;
        #|  mutable int hits_ = 0b1010'1010;
        #|};
        #|}  // namespace demo
        #|auto raw = R"delim(raw "string" \n)delim";
        #|auto lambda = [&](int x) mutable { return x * 2.0L; };
        #|int main() { std::vector<int> v{1, 2, 3}; for (auto& x : v) x <<= 1; co_return; }
      ),
    ),
    content=(
      #|1|[comment // C++ sample]
      #|2|[meta #include] [string <vector>]
      #|3|[keyword namespace] [meta demo] [punctuation {]
      #|4|[keyword template] [punctuation <][keyword typename] [type T][punctuation ,] [meta std][punctuation ::][type size_t] [type N] [operator =] [number 4][punctuation >]
      #|5|[keyword class] [type+declaration Box] [keyword final] [punctuation :] [keyword public] [type Base][punctuation <][type T][punctuation >] [punctuation {]
      #|6|[keyword public][punctuation :]
      #|7|  [keyword explicit] [function+declaration Box][punctuation (][type T] [variable+declaration v][punctuation )] [keyword noexcept] [punctuation :] [variable value_][punctuation {][meta std][punctuation ::][function move][punctuation (][variable v][punctuation )}] [punctuation {}]
      #|8|  [keyword virtual] [operator ~][function Box][punctuation ()] [keyword override] [operator =] [keyword default][punctuation ;]
      #|9|  [keyword constexpr] [keyword auto] [function+declaration get][punctuation ()] [keyword const] [operator ->] [keyword const] [type T][operator &] [punctuation {] [keyword return] [variable value_][punctuation ;] [punctuation }]
      #|10|  [keyword static_assert][punctuation (][keyword sizeof][punctuation (][type T][punctuation )] [operator >] [number 0][punctuation ,] [string "size"][punctuation );]
      #|11|[keyword private][punctuation :]
      #|12|  [type T] [variable+declaration value_][punctuation ;]
      #|13|  [keyword mutable] [type+builtin int] [variable+declaration hits_] [operator =] [number 0b1010'1010][punctuation ;]
      #|14|[punctuation };]
      #|15|[punctuation }]  [comment // namespace demo]
      #|16|[keyword auto] [variable+declaration raw] [operator =] [string R"delim(raw "string" \n)delim"][punctuation ;]
      #|17|[keyword auto] [variable+declaration lambda] [operator =] [punctuation [][operator &][punctuation ](][type+builtin int] [variable+declaration x][punctuation )] [keyword mutable] [punctuation {] [keyword return] [variable x] [operator *] [number 2.0L][punctuation ;] [punctuation };]
      #|18|[type+builtin int] [function+declaration main][punctuation ()] [punctuation {] [meta std][punctuation ::][type vector][punctuation <][type+builtin int][punctuation >] [variable+declaration v][punctuation {][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation };] [keyword for] [punctuation (][keyword auto][operator &] [variable+declaration x] [punctuation :] [variable v][punctuation )] [variable x] [operator <<=] [number 1][punctuation ;] [keyword co_return][punctuation ;] [punctuation }]
      #|
    ),
  )
}

///|
test "java" {
  inspect(
    show(
      @clike.Java,
      (
        #|/* Java sample */
        #|package com.example.demo;
        #|import java.util.*;
        #|@FunctionalInterface
        #|public interface Shape { double area(); }
        #|public final class Circle implements Shape, Comparable<Circle> {
        #|  private static final long SERIAL = 0x1FL;
        #|  private final double r;
        #|  /** Javadoc with {@link Shape} */
        #|  public Circle(double r) { this.r = r; }
        #|  @Override public double area() { return Math.PI * r * r; }
        #|  public int compareTo(Circle o) { return Double.compare(r, o.r); }
        #|  public static void main(String... args) throws Exception {
        #|    var list = new ArrayList<Circle>(List.of(new Circle(1.5e2), new Circle(.5)));
        #|    char c = '\u0041';
        #|    String text = """
        #|        text block "quoted"
        #|        """;
        #|    synchronized (list) { list.sort(null); }
        #|    switch (args.length) { case 0 -> System.out.println("none"); default -> {} }
        #|  }
        #|}
      ),
    ),
    content=(
      #|1|[comment /* Java sample */]
      #|2|[keyword package] [meta com][punctuation .][meta example][punctuation .][meta demo][punctuation ;]
      #|3|[keyword import] [meta java][punctuation .][meta util][punctuation .][operator *][punctuation ;]
      #|4|[meta @FunctionalInterface]
      #|5|[keyword public] [keyword interface] [type+declaration Shape] [punctuation {] [type+builtin double] [function+declaration area][punctuation ();] [punctuation }]
      #|6|[keyword public] [keyword final] [keyword class] [type+declaration Circle] [keyword implements] [type Shape][punctuation ,] [type Comparable][punctuation <][type Circle][punctuation >] [punctuation {]
      #|7|  [keyword private] [keyword static] [keyword final] [type+builtin long] [variable+declaration+readonly SERIAL] [operator =] [number 0x1FL][punctuation ;]
      #|8|  [keyword private] [keyword final] [type+builtin double] [variable+declaration r][punctuation ;]
      #|9|  [comment+doc /** Javadoc with {@link Shape} */]
      #|10|  [keyword public] [function+declaration Circle][punctuation (][type+builtin double] [variable+declaration r][punctuation )] [punctuation {] [variable+builtin this][punctuation .][property r] [operator =] [variable r][punctuation ;] [punctuation }]
      #|11|  [meta @Override] [keyword public] [type+builtin double] [function+declaration area][punctuation ()] [punctuation {] [keyword return] [type Math][punctuation .][property+readonly PI] [operator *] [variable r] [operator *] [variable r][punctuation ;] [punctuation }]
      #|12|  [keyword public] [type+builtin int] [function+declaration compareTo][punctuation (][type Circle] [variable+declaration o][punctuation )] [punctuation {] [keyword return] [type+builtin Double][punctuation .][function compare][punctuation (][variable r][punctuation ,] [variable o][punctuation .][property r][punctuation );] [punctuation }]
      #|13|  [keyword public] [keyword static] [type+builtin void] [function+declaration main][punctuation (][type+builtin String][punctuation ...] [variable+declaration args][punctuation )] [keyword throws] [type Exception] [punctuation {]
      #|14|    [keyword var] [variable+declaration list] [operator =] [keyword new] [type ArrayList][punctuation <][type Circle][punctuation >(][type List][punctuation .][function of][punctuation (][keyword new] [type Circle][punctuation (][number 1.5e2][punctuation ),] [keyword new] [type Circle][punctuation (][number .5][punctuation )));]
      #|15|    [type+builtin char] [variable+declaration c] [operator =] [string '][escape \u0041][string '][punctuation ;]
      #|16|    [type+builtin String] [variable+declaration text] [operator =] [string """]
      #|17|[string         text block "quoted"]
      #|18|[string         """][punctuation ;]
      #|19|    [keyword synchronized] [punctuation (][variable list][punctuation )] [punctuation {] [variable list][punctuation .][function sort][punctuation (][keyword null][punctuation );] [punctuation }]
      #|20|    [keyword switch] [punctuation (][variable args][punctuation .][property length][punctuation )] [punctuation {] [keyword case] [number 0] [operator ->] [type System][punctuation .][property out][punctuation .][function println][punctuation (][string "none"][punctuation );] [keyword default] [operator ->] [punctuation {}] [punctuation }]
      #|21|  [punctuation }]
      #|22|[punctuation }]
      #|
    ),
  )
}

///|
test "csharp" {
  inspect(
    show(
      @clike.CSharp,
      (
        #|// C# sample
        #|using System;
        #|using System.Collections.Generic;
        #|namespace Demo {
        #|  [Serializable]
        #|  public sealed class Person : IComparable<Person> {
        #|    public string Name { get; init; } = "";
        #|    private readonly int _age = 0x1F;
        #|    /// <summary>Doc comment</summary>
        #|    public async Task<int> RunAsync(int? x = null) {
        #|      var s = $"Hello {Name}, {x ?? 0:D2}";
        #|      var v = @"verbatim ""quoted"" \n";
        #|      foreach (var c in s) { if (c is 'a' or 'b') continue; }
        #|      return await Task.FromResult(_age >> 2);
        #|    }
        #|    #region Helpers
        #|    public static implicit operator string(Person p) => p.Name;
        #|    #endregion
        #|  }
        #|}
      ),
    ),
    content=(
      #|1|[comment // C# sample]
      #|2|[keyword using] [meta System][punctuation ;]
      #|3|[keyword using] [meta System][punctuation .][meta Collections][punctuation .][meta Generic][punctuation ;]
      #|4|[keyword namespace] [meta Demo] [punctuation {]
      #|5|  [punctuation [][meta Serializable][punctuation ]]
      #|6|  [keyword public] [keyword sealed] [keyword class] [type+declaration Person] [punctuation :] [type IComparable][punctuation <][type Person][punctuation >] [punctuation {]
      #|7|    [keyword public] [type+builtin string] [property+declaration Name] [punctuation {] [keyword get][punctuation ;] [keyword init][punctuation ;] [punctuation }] [operator =] [string ""][punctuation ;]
      #|8|    [keyword private] [keyword readonly] [type+builtin int] [variable+declaration _age] [operator =] [number 0x1F][punctuation ;]
      #|9|    [comment+doc /// <summary>Doc comment</summary>]
      #|10|    [keyword public] [keyword async] [type+builtin Task][punctuation <][type+builtin int][punctuation >] [function+declaration RunAsync][punctuation (][type+builtin int][operator ?] [variable+declaration x] [operator =] [keyword null][punctuation )] [punctuation {]
      #|11|      [keyword var] [variable+declaration s] [operator =] [string $"Hello ][escape {][type Name][escape }][string , ][escape {][variable x] [operator ??] [number 0][string :D2][escape }][string "][punctuation ;]
      #|12|      [keyword var] [variable+declaration v] [operator =] [string @"verbatim ][escape ""][string quoted][escape ""][string  \n"][punctuation ;]
      #|13|      [keyword foreach] [punctuation (][keyword var] [variable+declaration c] [keyword in] [variable s][punctuation )] [punctuation {] [keyword if] [punctuation (][variable c] [keyword is] [string 'a'] [keyword or] [string 'b'][punctuation )] [keyword continue][punctuation ;] [punctuation }]
      #|14|      [keyword return] [keyword await] [type+builtin Task][punctuation .][function FromResult][punctuation (][variable _age] [operator >>] [number 2][punctuation );]
      #|15|    [punctuation }]
      #|16|    [meta #region] [meta Helpers]
      #|17|    [keyword public] [keyword static] [keyword implicit] [keyword operator] [type+builtin string][punctuation (][type Person] [variable+declaration p][punctuation )] [operator =>] [variable p][punctuation .][property Name][punctuation ;]
      #|18|    [meta #endregion]
      #|19|  [punctuation }]
      #|20|[punctuation }]
      #|
    ),
  )
}

///|
test "kotlin" {
  inspect(
    show(
      @clike.Kotlin,
      (
        #|// Kotlin sample
        #|package demo
        #|import kotlin.math.*
        #|@JvmInline value class Meters(val v: Double)
        #|data class User(val name: String, var age: Int = 0) {
        #|  companion object { const val MAX = 0xFF }
        #|}
        #|sealed interface Expr
        #|fun <T : Comparable<T>> max(a: T, b: T): T = if (a > b) a else b
        #|suspend fun main(args: Array<String>) {
        #|  val s = "Hello ${args.firstOrNull() ?: "world"} and $MAX"
        #|  val raw = """raw
        #|    multi-line $s"""
        #|  val n = 1_000L + 3.5e3f.toLong()
        #|  when (val x = args.size) { 0 -> println("none"); in 1..3 -> println(x) else -> {} }
        #|  listOf(1, 2).map { it * 2 }.forEach(::println)
        #|  /* block /* nested */ comment */
        #|  val c = 'c'
        #|}
      ),
    ),
    content=(
      #|1|[comment // Kotlin sample]
      #|2|[keyword package] [meta demo]
      #|3|[keyword import] [meta kotlin][punctuation .][meta math][punctuation .][operator *]
      #|4|[meta @JvmInline] [keyword value] [keyword class] [type+declaration Meters][punctuation (][keyword val] [variable+declaration v][punctuation :] [type+builtin Double][punctuation )]
      #|5|[keyword data] [keyword class] [type+declaration User][punctuation (][keyword val] [variable+declaration name][punctuation :] [type+builtin String][punctuation ,] [keyword var] [variable+declaration age][punctuation :] [type+builtin Int] [operator =] [number 0][punctuation )] [punctuation {]
      #|6|  [keyword companion] [keyword object] [punctuation {] [keyword const] [keyword val] [variable+declaration+readonly MAX] [operator =] [number 0xFF] [punctuation }]
      #|7|[punctuation }]
      #|8|[keyword sealed] [keyword interface] [type+declaration Expr]
      #|9|[keyword fun] [punctuation <][type T] [punctuation :] [type+builtin Comparable][punctuation <][type T][punctuation >>] [function+declaration max][punctuation (][variable a][punctuation :] [type T][punctuation ,] [variable b][punctuation :] [type T][punctuation ):] [type T] [operator =] [keyword if] [punctuation (][variable a] [operator >] [variable b][punctuation )] [variable a] [keyword else] [variable b]
      #|10|[keyword suspend] [keyword fun] [function+declaration main][punctuation (][variable args][punctuation :] [type+builtin Array][punctuation <][type+builtin String][punctuation >)] [punctuation {]
      #|11|  [keyword val] [variable+declaration s] [operator =] [string "Hello ][escape ${][variable args][punctuation .][function firstOrNull][punctuation ()] [operator ?:] [string "world"][escape }][string  and ][escape $][variable+readonly MAX][string "]
      #|12|  [keyword val] [variable+declaration raw] [operator =] [string """raw]
      #|13|[string     multi-line ][escape $][variable s][string """]
      #|14|  [keyword val] [variable+declaration n] [operator =] [number 1_000L] [operator +] [number 3.5e3f][punctuation .][function toLong][punctuation ()]
      #|15|  [keyword when] [punctuation (][keyword val] [variable+declaration x] [operator =] [variable args][punctuation .][property size][punctuation )] [punctuation {] [number 0] [operator ->] [function println][punctuation (][string "none"][punctuation );] [keyword in] [number 1][operator ..][number 3] [operator ->] [function println][punctuation (][variable x][punctuation )] [keyword else] [operator ->] [punctuation {}] [punctuation }]
      #|16|  [function listOf][punctuation (][number 1][punctuation ,] [number 2][punctuation ).][function map] [punctuation {] [variable it] [operator *] [number 2] [punctuation }.][function forEach][punctuation (::][variable println][punctuation )]
      #|17|  [comment /* block /* nested */ comment */]
      #|18|  [keyword val] [variable+declaration c] [operator =] [string 'c']
      #|19|[punctuation }]
      #|
    ),
  )
}

///|
test "scala" {
  inspect(
    show(
      @clike.Scala,
      (
        #|// Scala sample
        #|package demo
        #|import scala.collection.mutable
        #|/** Doc comment */
        #|sealed trait Shape
        #|case class Circle(r: Double) extends Shape
        #|object Main extends App {
        #|  implicit val ord: Ordering[Int] = Ordering.Int
        #|  def area(s: Shape): Double = s match {
        #|    case Circle(r) if r > 0 => math.Pi * r * r
        #|    case _ => 0.0
        #|  }
        #|  val xs = List(1, 2, 3).map(_ * 2).filter(x => x > 2)
        #|  val s = s"interp ${xs.size} and $xs"
        #|  val raw = """triple
        #|    quoted"""
        #|  val sym = 'sym
        #|  lazy val n = 0xFFL + 1.5e3
        #|  for (x <- xs; if x % 2 == 0) yield x
        #|}
      ),
    ),
    content=(
      #|1|[comment // Scala sample]
      #|2|[keyword package] [meta demo]
      #|3|[keyword import] [meta scala][punctuation .][meta collection][punctuation .][meta mutable]
      #|4|[comment+doc /** Doc comment */]
      #|5|[keyword sealed] [keyword trait] [type+declaration Shape]
      #|6|[keyword case] [keyword class] [type+declaration Circle][punctuation (][variable r][punctuation :] [type+builtin Double][punctuation )] [keyword extends] [type Shape]
      #|7|[keyword object] [type+declaration Main] [keyword extends] [type App] [punctuation {]
      #|8|  [keyword implicit] [keyword val] [variable+declaration ord][punctuation :] [type Ordering][punctuation [][type+builtin Int][punctuation ]] [operator =] [type Ordering][punctuation .][property Int]
      #|9|  [keyword def] [function+declaration area][punctuation (][variable s][punctuation :] [type Shape][punctuation ):] [type+builtin Double] [operator =] [variable s] [keyword match] [punctuation {]
      #|10|    [keyword case] [type Circle][punctuation (][variable r][punctuation )] [keyword if] [variable r] [operator >] [number 0] [operator =>] [variable math][punctuation .][property Pi] [operator *] [variable r] [operator *] [variable r]
      #|11|    [keyword case] [keyword _] [operator =>] [number 0.0]
      #|12|  [punctuation }]
      #|13|  [keyword val] [variable+declaration xs] [operator =] [type+builtin List][punctuation (][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation ).][function map][punctuation (][keyword _] [operator *] [number 2][punctuation ).][function filter][punctuation (][variable x] [operator =>] [variable x] [operator >] [number 2][punctuation )]
      #|14|  [keyword val] [variable+declaration s] [operator =] [string s"interp ][escape ${][variable xs][punctuation .][property size][escape }][string  and ][escape $][variable xs][string "]
      #|15|  [keyword val] [variable+declaration raw] [operator =] [string """triple]
      #|16|[string     quoted"""]
      #|17|  [keyword val] [variable+declaration sym] [operator =] [string 'sym]
      #|18|  [keyword lazy] [keyword val] [variable+declaration n] [operator =] [number 0xFFL] [operator +] [number 1.5e3]
      #|19|  [keyword for] [punctuation (][variable x] [operator <-] [variable xs][punctuation ;] [keyword if] [variable x] [operator %] [number 2] [operator ==] [number 0][punctuation )] [keyword yield] [variable x]
      #|20|[punctuation }]
      #|
    ),
  )
}

///|
test "objective-c" {
  inspect(
    show(
      @clike.ObjectiveC,
      (
        #|// Objective-C sample
        #|#import <Foundation/Foundation.h>
        #|@interface Person : NSObject <NSCopying>
        #|@property (nonatomic, copy) NSString *name;
        #|- (instancetype)initWithName:(NSString *)name;
        #|+ (void)sayHello;
        #|@end
        #|@implementation Person
        #|- (instancetype)initWithName:(NSString *)name {
        #|  if ((self = [super init])) { _name = [name copy]; }
        #|  return self;
        #|}
        #|+ (void)sayHello { NSLog(@"Hello %@, %d", @"world", 42); }
        #|@end
        #|int main(void) {
        #|  @autoreleasepool {
        #|    NSArray *a = @[@1, @2.5, @YES];
        #|    NSDictionary *d = @{@"k": @"v"};
        #|    id block = ^(int x) { return x * 2; };
        #|  }
        #|  return 0;
        #|}
      ),
    ),
    content=(
      #|1|[comment // Objective-C sample]
      #|2|[meta #import] [string <Foundation/Foundation.h>]
      #|3|[keyword @interface] [type+declaration Person] [punctuation :] [type NSObject] [punctuation <][type NSCopying][punctuation >]
      #|4|[keyword @property] [punctuation (][keyword nonatomic][punctuation ,] [keyword copy][punctuation )] [type NSString] [operator *][variable+declaration name][punctuation ;]
      #|5|[operator -] [punctuation (][type+builtin instancetype][punctuation )][function+declaration initWithName][punctuation :(][type NSString] [operator *][punctuation )][variable+declaration name][punctuation ;]
      #|6|[operator +] [punctuation (][type+builtin void][punctuation )][function+declaration sayHello][punctuation ;]
      #|7|[keyword @end]
      #|8|[keyword @implementation] [type+declaration Person]
      #|9|[operator -] [punctuation (][type+builtin instancetype][punctuation )][function+declaration initWithName][punctuation :(][type NSString] [operator *][punctuation )][variable+declaration name] [punctuation {]
      #|10|  [keyword if] [punctuation ((][variable+builtin self] [operator =] [punctuation [][variable+builtin super] [function init][punctuation ]))] [punctuation {] [variable _name] [operator =] [punctuation [][variable name] [function copy][punctuation ];] [punctuation }]
      #|11|  [keyword return] [variable+builtin self][punctuation ;]
      #|12|[punctuation }]
      #|13|[operator +] [punctuation (][type+builtin void][punctuation )][function+declaration sayHello] [punctuation {] [function+builtin NSLog][punctuation (][string @"Hello %@, %d"][punctuation ,] [string @"world"][punctuation ,] [number 42][punctuation );] [punctuation }]
      #|14|[keyword @end]
      #|15|[type+builtin int] [function+declaration main][punctuation (][type+builtin void][punctuation )] [punctuation {]
      #|16|  [keyword @autoreleasepool] [punctuation {]
      #|17|    [type NSArray] [operator *][variable+declaration a] [operator =] [punctuation @[][number @1][punctuation ,] [number @2.5][punctuation ,] [punctuation @][keyword YES][punctuation ];]
      #|18|    [type NSDictionary] [operator *][variable+declaration d] [operator =] [punctuation @{][string @"k"][punctuation :] [string @"v"][punctuation };]
      #|19|    [type+builtin id] [variable+declaration block] [operator =] [operator ^][punctuation (][type+builtin int] [variable+declaration x][punctuation )] [punctuation {] [keyword return] [variable x] [operator *] [number 2][punctuation ;] [punctuation };]
      #|20|  [punctuation }]
      #|21|  [keyword return] [number 0][punctuation ;]
      #|22|[punctuation }]
      #|
    ),
  )
}

///|
test "dart" {
  inspect(
    show(
      @clike.Dart,
      (
        #|import 'dart:math';
        #|// comment
        #|@override
        #|class Foo extends Bar {
        #|  final int x = 0x1F_FF;
        #|  String s = "a $x ${x + 1} b";
        #|  var r = r'raw $x';
        #|  var t = """multi
        #|line $y""";
        #|  /* nested /* c */ */
        #|  void f() => print(Foo());
        #|}
      ),
    ),
    content=(
      #|1|[keyword import] [string 'dart:math'][punctuation ;]
      #|2|[comment // comment]
      #|3|[meta @override]
      #|4|[keyword class] [type+declaration Foo] [keyword extends] [type Bar] [punctuation {]
      #|5|  [keyword final] [type+builtin int] [variable+declaration x] [operator =] [number 0x1F_FF][punctuation ;]
      #|6|  [type+builtin String] [variable+declaration s] [operator =] [string "a ][escape $][variable x][string  ][escape ${][variable x] [operator +] [number 1][escape }][string  b"][punctuation ;]
      #|7|  [keyword var] [variable+declaration r] [operator =] [string r'raw $x'][punctuation ;]
      #|8|  [keyword var] [variable+declaration t] [operator =] [string """multi]
      #|9|[string line ][escape $][variable y][string """][punctuation ;]
      #|10|  [comment /* nested /* c */ */]
      #|11|  [type+builtin void] [function+declaration f][punctuation ()] [operator =>] [function print][punctuation (][type Foo][punctuation ());]
      #|12|[punctuation }]
      #|
    ),
  )
}

///|
test "glsl" {
  inspect(
    show(
      @clike.Glsl,
      (
        #|#version 330 core
        #|uniform mat4 transform;
        #|in vec3 position;
        #|out vec4 color;
        #|void main() {
        #|  gl_Position = transform * vec4(position, 1.0);
        #|  color = vec4(normalize(position) * 0.5 + 0.5, 1.0);
        #|}
      ),
    ),
    content=(
      #|1|[meta #version] [meta 330 core]
      #|2|[keyword uniform] [type+builtin mat4] [variable+declaration transform][punctuation ;]
      #|3|[keyword in] [type+builtin vec3] [variable+declaration position][punctuation ;]
      #|4|[keyword out] [type+builtin vec4] [variable+declaration color][punctuation ;]
      #|5|[type+builtin void] [function+declaration main][punctuation ()] [punctuation {]
      #|6|  [variable+builtin gl_Position] [operator =] [variable transform] [operator *] [type+builtin vec4][punctuation (][variable position][punctuation ,] [number 1.0][punctuation );]
      #|7|  [variable color] [operator =] [type+builtin vec4][punctuation (][function+builtin normalize][punctuation (][variable position][punctuation )] [operator *] [number 0.5] [operator +] [number 0.5][punctuation ,] [number 1.0][punctuation );]
      #|8|[punctuation }]
      #|
    ),
  )
}

///|
test "nesc" {
  inspect(
    show(
      @clike.NesC,
      (
        #|module BlinkC @safe() {
        #|  uses interface Timer<TMilli> as Timer0;
        #|}
        #|implementation {
        #|  event void Boot.booted() { call Timer0.startPeriodic(250); }
        #|  nx_struct msg { uint8_t len; };
        #|}
      ),
    ),
    content=(
      #|1|[keyword module] [variable BlinkC] [punctuation @][function safe][punctuation ()] [punctuation {]
      #|2|  [keyword uses] [keyword interface] [type Timer][punctuation <][type TMilli][punctuation >] [keyword as] [variable Timer0][punctuation ;]
      #|3|[punctuation }]
      #|4|[keyword implementation] [punctuation {]
      #|5|  [keyword event] [type+builtin void] [variable+declaration Boot][punctuation .][function booted][punctuation ()] [punctuation {] [keyword call] [variable Timer0][punctuation .][function startPeriodic][punctuation (][number 250][punctuation );] [punctuation }]
      #|6|  [keyword nx_struct] [type+declaration msg] [punctuation {] [type uint8_t] [variable+declaration len][punctuation ;] [punctuation };]
      #|7|[punctuation }]
      #|
    ),
  )
}

///|
test "squirrel" {
  inspect(
    show(
      @clike.Squirrel,
      (
        #|# hash comment
        #|local table = { a = 1, b = @"verbatim
        #|""quoted"" line" };
        #|function add(x, y) { return x + y; }
        #|class Point extends Base {
        #|  constructor(x) { this.x = x; }
        #|}
      ),
    ),
    content=(
      #|1|[comment # hash comment]
      #|2|[keyword local] [variable+declaration table] [operator =] [punctuation {] [variable a] [operator =] [number 1][punctuation ,] [variable b] [operator =] [string @"verbatim]
      #|3|[escape ""][string quoted][escape ""][string  line"] [punctuation };]
      #|4|[keyword function] [function+declaration add][punctuation (][variable x][punctuation ,] [variable y][punctuation )] [punctuation {] [keyword return] [variable x] [operator +] [variable y][punctuation ;] [punctuation }]
      #|5|[keyword class] [type+declaration Point] [keyword extends] [variable Base] [punctuation {]
      #|6|  [keyword constructor][punctuation (][variable x][punctuation )] [punctuation {] [variable+builtin this][punctuation .][property x] [operator =] [variable x][punctuation ;] [punctuation }]
      #|7|[punctuation }]
      #|
    ),
  )
}

///|
test "ceylon" {
  inspect(
    show(
      @clike.Ceylon,
      (
        #|"Run the module."
        #|shared void run() {
        #|    value greeting = "Hello, ``name`` and ``count + 1``";
        #|    String multi = """verbatim
        #|                      text""";
        #|    Integer hex = #FF + $1010 + 1k;
        #|    print(greeting.uppercased);
        #|}
      ),
    ),
    content=(
      #|1|[string "Run the module."]
      #|2|[keyword shared] [keyword void] [function+declaration run][punctuation ()] [punctuation {]
      #|3|    [keyword value] [variable+declaration greeting] [operator =] [string "Hello, ][escape ``][variable name][escape ``][string  and ][escape ``][variable count] [operator +] [number 1][escape ``][string "][punctuation ;]
      #|4|    [type String] [variable+declaration multi] [operator =] [string """verbatim]
      #|5|[string                       text"""][punctuation ;]
      #|6|    [type Integer] [variable+declaration hex] [operator =] [number #FF] [operator +] [number $1010] [operator +] [number 1k][punctuation ;]
      #|7|    [function print][punctuation (][variable greeting][punctuation .][property uppercased][punctuation );]
      #|8|[punctuation }]
      #|
    ),
  )
}

///|
test "objective-c++" {
  inspect(
    show(
      @clike.ObjectiveCpp,
      (
        #|@interface Box : NSObject
        #|@property (nonatomic) std::vector<int> items;
        #|@end
        #|template <typename T> T twice(T x) { return [Helper scale:x by:2]; }
      ),
    ),
    content=(
      #|1|[keyword @interface] [type+declaration Box] [punctuation :] [type NSObject]
      #|2|[keyword @property] [punctuation (][keyword nonatomic][punctuation )] [meta std][punctuation ::][type vector][punctuation <][type+builtin int][punctuation >] [variable+declaration items][punctuation ;]
      #|3|[keyword @end]
      #|4|[keyword template] [punctuation <][keyword typename] [type T][punctuation >] [type T] [function+declaration twice][punctuation (][type T] [variable+declaration x][punctuation )] [punctuation {] [keyword return] [punctuation [][type Helper] [function scale][punctuation :][variable x] [function by][punctuation :][number 2][punctuation ];] [punctuation }]
      #|
    ),
  )
}
