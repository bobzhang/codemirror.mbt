// Inputs for the golden highlighting snapshots: the token samples of
// editor/test/samples.js, excerpts of files in this repository, and
// hand-written samples for languages that had none. Changing an input
// changes its snapshots; keep inputs stable and add new ones instead.

///|
pub let sample_apl : String =
  #|⍝ comment
  #|X←⍳10
  #|+/X×2
  #|'str' "dq"
  #|(⍴X)⍴¯1.5 ⍬
  #|A∘.×B ⌽⊖X # c

///|
pub let sample_asciiarmor : String =
  #|-----BEGIN PGP MESSAGE-----
  #|Version: GnuPG v2
  #|Comment: hi
  #|
  #|hQEMA+/x=
  #| bad!
  #|-----END PGP MESSAGE-----
  #|trailing

///|
pub let sample_asn1 : String =
  #|MyModule DEFINITIONS AUTOMATIC TAGS ::= BEGIN
  #|  -- a comment
  #|  Rec ::= SEQUENCE {
  #|    a INTEGER (0..255) OPTIONAL,
  #|    b OCTET STRING DEFAULT '0A'H,
  #|    c BIT STRING ::= '1010'B,
  #|    d "multi
  #| line" | x ^ y
  #|  }
  #|  obj OBJECT-TYPE
  #|    MAX-ACCESS read-only
  #|    STATUS current
  #|    DESCRIPTION "esc \" q"
  #|  ::= { foo 1 }
  #|  ACTIONS GET [3] IMPLICIT
  #|END

///|
pub let sample_asterisk : String =
  #|; comment
  #|;-- block
  #|comment --;
  #|[context]
  #|exten => 100,1,Answer()
  #|same => n,Dial(SIP/${EXTEN},30)
  #|include => other
  #|#include extra.conf
  #|exten = bad

///|
pub let sample_brainfuck : String =
  #|++++[>++<-]>. comment here
  #|# hash
  #|[ loop comment ]
  #|,.<>

///|
pub let sample_clike : String =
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
  #|

///|
pub let sample_cpp : String =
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
  #|

///|
pub let sample_csharp : String =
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
  #|

///|
pub let sample_java : String =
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
  #|

///|
pub let sample_kotlin : String =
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
  #|

///|
pub let sample_scala : String =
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
  #|

///|
pub let sample_dart : String =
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

///|
pub let sample_objective_c : String =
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
  #|

///|
pub let sample_clojure : String =
  #|; Clojure sample
  #|(ns demo.core
  #|  (:require [clojure.string :as str]))
  #|;; doc comment
  #|(defn greet
  #|  "Docstring here"
  #|  [name & {:keys [loud?] :or {loud? false}}]
  #|  (let [msg (str "Hello, " name "!")]
  #|    (if loud? (str/upper-case msg) msg)))
  #|(def nums [1 2.5 3/4 0x1F 1e3 \a \newline])
  #|(defmacro unless [test & body] `(if (not ~test) (do ~@body)))
  #|#{:a :b} #"regex\d+" #_(ignored form)
  #|(->> nums (map inc) (filter odd?) (reduce +))
  #|@atom-ref 'quoted nil true
  #|

///|
pub let sample_cmake : String =
  #|# comment
  #|cmake_minimum_required(VERSION 3.10)
  #|project (Foo)
  #|set(VAR "a ${B} \$c" 'q')
  #|if(${X} STREQUAL "multi
  #|line")
  #|  message($ENV{HOME} 42)
  #|endif()

///|
pub let sample_cobol : String =
  #|000100 IDENTIFICATION DIVISION.
  #|000200 PROGRAM-ID. HELLO.
  #|      * comment line
  #|000300 PROCEDURE DIVISION.
  #|           DISPLAY "Hello" 'x'.
  #|           MOVE 12.5 TO WS-X -3 +4 0x1F.
  #|           STOP RUN.                                            AAAAAAAA

///|
pub let sample_coffeescript : String =
  #|# comment
  #|### block
  #|comment ###
  #|class Foo extends Bar
  #|  constructor: (@x, y = 1.5) ->
  #|    @z = [1, 0x1F, 2e3]
  #|    if x is on and not y
  #|      return "str #{x}"
  #|  method: =>
  #|    s = '''triple
  #|    quoted'''
  #|    r = /regex/g
  #|    a = b / c
  #|    obj = {a: 1, b: 2}
  #|    obj.prop?.call()

///|
pub let sample_commonlisp : String =
  #|; comment
  #|(defun square (x)
  #|  "doc"
  #|  (let ((y (* x x)))
  #|    #| block
  #|    |# (format t "~a" y) #'car :key &rest 1.5e3 #x1F |sym|))

///|
pub let sample_crystal : String =
  #|# comment
  #|require "http/server"
  #|module Foo
  #|  abstract def bar
  #|  class Baz < Qux(Int32)
  #|    @[JSON::Field(key: "x")]
  #|    property x : String?
  #|    @@count = 0_i64
  #|    def initialize(@x = nil)
  #|      if x.nil? && !y
  #|        puts "hi #{@x} {{ macro }} done"
  #|      elsif x == :sym || x === :"quoted"
  #|        a = [1, 2.5e3, 0x1F, 0o17, 0b101]
  #|      else
  #|        h = {"a" => 'c', 'b' => '\n'}
  #|      end
  #|      %w(a b c) + %r{re#{1}} + %q<raw> + %(paren)
  #|      x %= 3
  #|      %var
  #|      s = <<-EOS
  #|        heredoc #{interp}
  #|        EOS
  #|      t = <<-'RAW'
  #|        raw #{no}
  #|      RAW
  #|    end
  #|    def +(other) end
  #|    def []=(i, v); end
  #|  end
  #|  macro m(name)
  #|    {% for x in [1] %}
  #|      def {{name.id}}; end
  #|    {% end %}
  #|  end
  #|  lib C
  #|    fun puts(s : UInt8*) : Int32
  #|  end
  #|  x = y ? a : b
  #|  case z
  #|  when 1 then 2
  #|  end
  #|end

///|
pub let sample_css : String = "/* BASICS */\n\n.CodeMirror {\n  /* Set height, width, borders, and global font properties here */\n  font-family: monospace;\n  height: 300px;\n  color: black;\n  direction: ltr;\n}\n\n/* PADDING */\n\n.CodeMirror-lines {\n  padding: 4px 0; /* Vertical padding around content */\n}\n.CodeMirror pre.CodeMirror-line,\n.CodeMirror pre.CodeMirror-line-like {\n  padding: 0 4px; /* Horizontal padding of content */\n}\n\n.CodeMirror-scrollbar-filler, .CodeMirror-gutter-filler {\n  background-color: white; /* The little square between H and V scrollbars */\n}\n\n/* GUTTER */\n\n.CodeMirror-gutters {\n  border-right: 1px solid #ddd;\n  background-color: #f7f7f7;\n  white-space: nowrap;\n}\n.CodeMirror-linenumbers {}\n.CodeMirror-linenumber {\n  padding: 0 3px 0 5px;\n  min-width: 20px;\n  text-align: right;\n  color: #999;\n  white-space: nowrap;\n}\n\n.CodeMirror-guttermarker { color: black; }\n.CodeMirror-guttermarker-subtle { color: #999; }\n\n/* CURSOR */\n\n.CodeMirror-cursor {\n  border-left: 1px solid black;\n  border-right: none;\n  width: 0;\n}\n/* Shown when moving in bi-directional text */\n.CodeMirror div.CodeMirror-secondarycursor {\n  border-left: 1px solid silver;\n}\n.cm-fat-cursor .CodeMirror-cursor {\n  width: auto;\n  border: 0 !important;\n  background: #7e7;\n}\n.cm-fat-cursor div.CodeMirror-cursors {\n  z-index: 1;\n}\n.cm-fat-cursor .CodeMirror-line::selection,\n.cm-fat-cursor .CodeMirror-line > span::selection, \n.cm-fat-cursor .CodeMirror-line > span > span::selection { background: transparent; }\n.cm-fat-cursor .CodeMirror-line::-moz-selection,\n.cm-fat-cursor .CodeMirror-line > span::-moz-selection,\n.cm-fat-cursor .CodeMirror-line > span > span::-moz-selection { background: transparent; }\n.cm-fat-cursor { caret-color: transparent; }\n@-moz-keyframes blink {\n  0% {}\n  50% { background-color: transparent; }\n  100% {}\n}\n@-webkit-keyframes blink {\n  0% {}\n  50% { background-color: transparent; }\n  100% {}\n}\n@keyframes blink {\n  0% {}\n  50% { background-color: transparent; }\n  100% {}\n}\n\n/* Can style cursor different in overwrite (non-insert) mode */\n.CodeMirror-overwrite .CodeMirror-cursor {}\n\n.cm-tab { display: inline-block; text-decoration: inherit; }\n\n.CodeMirror-rulers {\n  position: absolute;\n  left: 0; right: 0; top: -50px; bottom: 0;\n  overflow: hidden;\n}\n.CodeMirror-ruler {\n  border-left: 1px solid #ccc;\n  top: 0; bottom: 0;\n  position: absolute;\n}\n\n/* DEFAULT THEME */\n\n.cm-s-default .cm-header {color: blue;}\n.cm-s-default .cm-quote {color: #090;}\n.cm-negative {color: #d44;}\n.cm-positive {color: #292;}\n.cm-header, .cm-strong {font-weight: bold;}\n.cm-em {font-style: italic;}\n.cm-link {text-decoration: underline;}\n.cm-strikethrough {text-decoration: line-through;}\n\n.cm-s-default .cm-keyword {color: #708;}\n.cm-s-default .cm-atom {color: #219;}\n.cm-s-default .cm-number {color: #164;}\n.cm-s-default .cm-def {color: #00f;}\n.cm-s-default .cm-variable,\n.cm-s-default .cm-punctuation,\n.cm-s-default .cm-property,\n.cm-s-default .cm-operator {}\n.cm-s-default .cm-variable-2 {color: #05a;}\n.cm-s-default .cm-variable-3, .cm-s-default .cm-type {color: #085;}\n.cm-s-default .cm-comment {color: #a50;}\n.cm-s-default .cm-string {color: #a11;}\n.cm-s-default .cm-string-2 {color: #f50;}\n.cm-s-default .cm-meta {color: #555;}\n.cm-s-default .cm-qualifier {color: #555;}\n.cm-s-default .cm-builtin {color: #30a;}\n.cm-s-default .cm-bracket {color: #997;}\n.cm-s-default .cm-tag {color: #170;}\n.cm-s-default .cm-attribute {color: #00c;}\n.cm-s-default .cm-hr {color: #999;}\n.cm-s-default .cm-link {color: #00c;}\n\n.cm-s-default .cm-error {color: #f00;}\n.cm-invalidchar {color: #f00;}\n\n.CodeMirror-composing { border-bottom: 2px solid; }\n\n/* Default styles for common addons */\n\ndiv.CodeMirror span.CodeMirror-matchingbracket {color: #0b0;}\ndiv.CodeMirror span.CodeMirror-nonmatchingbracket {color: #a22;}\n.CodeMirror-matchingtag { background: rgba(255, 150, 0, .3); }\n.CodeMirror-activeline-background {background: #e8f2ff;}\n\n/* STOP */\n\n/* The rest of this file contains styles related to the mechanics of\n   the editor. You probably shouldn't touch them. */\n\n.CodeMirror {\n  position: relative;\n  overflow: hidden;\n  background: white;\n}\n\n.CodeMirror-scroll {\n  overflow: scroll !important; /* Things will break if this is overridden */\n  /* 50px is the magic margin used to hide the element's real scrollbars */\n"

///|
pub let sample_scss : String =
  #|// SCSS sample
  #|@use 'sass:math';
  #|$primary: #3c4fe0 !default;
  #|$sizes: (small: 12px, large: 24px);
  #|@mixin center($w: 100%) { display: flex; width: $w; }
  #|.card {
  #|  @include center(50%);
  #|  color: darken($primary, 10%);
  #|  &:hover { color: rgba(0, 0, 0, .5); }
  #|  &__title { font: bold #{math.div(16px, 2)}/1.5 "Helvetica", sans-serif; }
  #|  /* block
  #|     comment */
  #|  @each $name, $size in $sizes { .text-#{$name} { font-size: $size; } }
  #|  @if $primary == blue { border: 1px solid; } @else { border: none; }
  #|}
  #|%placeholder { margin: 0 auto; }
  #|.btn { @extend %placeholder; }
  #|

///|
pub let sample_less : String =
  #|// Less sample
  #|@import (reference) "base.less";
  #|@primary: #3c4fe0;
  #|@width: 10px;
  #|.mixin(@color; @padding: 2px) { color: @color; padding: @padding; }
  #|.box {
  #|  .mixin(@primary);
  #|  width: (@width * 2);
  #|  &:extend(.base all);
  #|  @media (min-width: 768px) { width: ~"calc(100% - @{width})"; }
  #|  .inner when (iscolor(@primary)) { background: fade(@primary, 50%); }
  #|  /* block comment */
  #|}
  #|@plugin "my-plugin";
  #|@detached: { background: red; };
  #|

///|
pub let sample_gss : String =
  #|// SCSS sample
  #|@use 'sass:math';
  #|$primary: #3c4fe0 !default;
  #|$sizes: (small: 12px, large: 24px);
  #|@mixin center($w: 100%) { display: flex; width: $w; }
  #|.card {
  #|  @include center(50%);
  #|  color: darken($primary, 10%);
  #|  &:hover { color: rgba(0, 0, 0, .5); }
  #|  &__title { font: bold #{math.div(16px, 2)}/1.5 "Helvetica", sans-serif; }
  #|  /* block
  #|     comment */
  #|  @each $name, $size in $sizes { .text-#{$name} { font-size: $size; } }
  #|  @if $primary == blue { border: 1px solid; } @else { border: none; }
  #|}
  #|%placeholder { margin: 0 auto; }
  #|.btn { @extend %placeholder; }
  #|

///|
pub let sample_cypher : String =
  #|// Cypher sample
  #|MATCH (p:Person {name: 'Alice'})-[:KNOWS*1..3]->(f:Person)
  #|WHERE f.age > 30 AND NOT f.name STARTS WITH "B"
  #|WITH p, collect(f) AS friends, count(*) AS n
  #|OPTIONAL MATCH (p)-[r:LIKES]->(m:Movie)
  #|RETURN p.name, size(friends), avg(m.rating) AS rating
  #|ORDER BY rating DESC SKIP 0 LIMIT 10;
  #|CREATE (n:Node {id: 0x1F, score: 1.5e3, tags: ['a', 'b'], ok: true, none: null});
  #|MERGE (a)-[:REL]->(b) ON CREATE SET a.created = timestamp();
  #|CALL db.labels() YIELD label RETURN label;
  #|/* block
  #|   comment */
  #|UNWIND $list AS item RETURN item;
  #|

///|
pub let sample_d : String =
  #|// D sample
  #|module demo.app;
  #|import std.stdio, std.algorithm;
  #|/++ nested /+ doc +/ comment +/
  #|/** Doc comment */
  #|struct Point(T) { T x, y; @property T len() const pure nothrow @safe { return x + y; } }
  #|class Animal { abstract string speak(); }
  #|void main(string[] args) {
  #|  auto xs = [1, 2, 3].map!(a => a * 2).array;
  #|  immutable s = "dq\n" ~ `wysiwyg \n` ~ r"raw" ~ q{token string};
  #|  ulong n = 0xFF_FFUL + 0b1010 + 1.5e3L;
  #|  foreach (i, x; xs) writeln(i, ": ", x);
  #|  static if (is(typeof(n) == ulong)) { pragma(msg, "ulong"); }
  #|  scope(exit) writeln("bye");
  #|  char c = '\'';
  #|}
  #|

///|
pub let sample_diff : String = "diff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -1,2 +1,2 @@\n-old line  \n+new line\n context\n\t \n+trail\t"

///|
pub let sample_django : String =
  #|<ul>{% for item in items %}
  #|  <li class="x">{{ item.name|upper }} {{ 12.5 }} {{ 'str' }}</li>
  #|{% endfor %}</ul>
  #|{# comment #}
  #|{% comment %}block <b>x</b>{% endcomment %}
  #|{% if a == b and not c %}y{% endif %}

///|
pub let sample_dockerfile : String =
  #|# syntax=docker/dockerfile:1
  #|FROM node:20-alpine AS build
  #|ARG VERSION=1.0
  #|ENV NODE_ENV=production \
  #|    PORT=8080
  #|WORKDIR /app
  #|COPY --chown=node:node package*.json ./
  #|RUN npm ci && \
  #|    npm run build # trailing comment
  #|RUN ["sh", "-c", "echo $PORT"]
  #|EXPOSE 8080/tcp
  #|HEALTHCHECK --interval=30s CMD curl -f http://localhost:8080/ || exit 1
  #|FROM scratch
  #|COPY --from=build /app/dist /dist
  #|LABEL maintainer="someone" version="$VERSION"
  #|ENTRYPOINT ["/dist/server"]
  #|CMD ["--port", "8080"]
  #|onbuild run echo lowercase
  #|

///|
pub let sample_dtd : String =
  #|<?xml version="1.0"?>
  #|<!-- comment -->
  #|<!DOCTYPE note [
  #|<!ELEMENT note (to,from,heading?,body+)>
  #|<!ATTLIST note id CDATA #REQUIRED>
  #|<!ENTITY % ent "value">
  #|]>
  #|>

///|
pub let sample_dylan : String =
  #|Module: hello-world
  #|Author: someone
  #|// Dylan sample
  #|define library hello-world
  #|  use common-dylan;
  #|end library;
  #|define class <point> (<object>)
  #|  slot x :: <integer> = 0, init-keyword: x:;
  #|  constant slot y :: <float> = 1.5;
  #|end class <point>;
  #|define method distance (p :: <point>, q :: <point>) => (d :: <float>)
  #|  let dx = p.x - q.x;
  #|  /* block
  #|     comment */
  #|  if (dx > 0) sqrt(dx * dx) else -dx end if
  #|end method distance;
  #|define function main () => ()
  #|  format-out("Hello, %s! %d\n", "world", #x1F);
  #|  for (i from 0 below 10) signal("oops") end;
  #|end function main;
  #|main();
  #|

///|
pub let sample_ebnf : String =
  #|(* comment *)
  #|/* c2 */
  #|letter = "A" | 'B' | [a-z\]] ;
  #|digit := "0" ;
  #|%% header
  #|%token NAME
  #|$$ = $1 + <<rule>> .
  #|foo(bar) // line
  #|return x

///|
pub let sample_ecl : String =
  #|#option ('x', true);
  #|// comment
  #|Person := RECORD
  #|  STRING20 name;
  #|  UNSIGNED4 age;
  #|END;
  #|ds := DATASET('file', Person, THOR);
  #|/* block */
  #|OUTPUT(SORT(ds, age), NAMED('x'));
  #|IF(TRUE, 1.5, 0)

///|
pub let sample_eiffel : String =
  #|note
  #|  description: "Hello %"q"
  #|class HELLO
  #|create make
  #|feature
  #|  make
  #|    local x: INTEGER
  #|    do
  #|      x := 0x1F + 12 + 3.5 -- comment
  #|      Result := x and then True
  #|    end
  #|end

///|
pub let sample_elm : String =
  #|module Main exposing (..)
  #|-- comment
  #|{- block {- nested -} -}
  #|import Html exposing (text)
  #|main =
  #|  text "Hello \"x\""
  #|type alias Model = { x : Int }
  #|f x = if x > 0x1F then 'c' else 1.5e3
  #|shader = [glsl| void main() {} |]
  #|s = """multi
  #|line"""

///|
pub let sample_erlang : String =
  #|-module(foo).
  #|-export([start/0, loop/1]).
  #|-type t() :: integer().
  #|-record(rec, {a = 1, b}).
  #|%% comment
  #|start() ->
  #|    Pid = spawn(fun() -> loop(0) end),
  #|    erlang:put(key, 'quoted atom'),
  #|    foo:put(x),
  #|    R = #rec{a = 2},
  #|    X = R#rec.a,
  #|    case X of
  #|        1 when is_integer(X) -> ok;
  #|        _ -> {error, "multi
  #| line"}
  #|    end,
  #|    try bar() catch _:_ -> ok after done end,
  #|    receive
  #|        {msg, M} -> io:format("~p~n", [M])
  #|    after 1000 -> timeout
  #|    end,
  #|    B = <<1, 2:8>>,
  #|    N = 16#ff + 2.5e-3 + 3. + $a + $\n + $\q,
  #|    F = fun lists:map/2, G = 'f'/1,
  #|    ?MODULE, ?LINE,
  #|    A =:= B orelse A =/= B, A =< B, A >= B, A || B, L <- Ls, Pid ! hi,
  #|    true.
  #|'multi
  #| atom'.

///|
pub let sample_factor : String =
  #|USING: kernel math ;
  #|IN: foo
  #|! comment
  #|: sq ( x -- y ) dup * ; inline
  #|"str\" ing" 12 3.5 -1/2 t f
  #|[ 1 + ] map
  #|TUPLE: point x y ;
  #|M: point foo x>> ;

///|
pub let sample_fcl : String =
  #|FUNCTION_BLOCK test
  #|VAR_INPUT
  #|  x : REAL;
  #|END_VAR
  #|(* comment *)
  #|FUZZIFY x
  #|  TERM low := (0, 1) (1.5e2, 0);
  #|END_FUZZIFY
  #|RULEBLOCK r
  #|  RULE 1 : IF x IS low THEN y IS high; // c
  #|END_RULEBLOCK
  #|END_FUNCTION_BLOCK

///|
pub let sample_forth : String =
  #|: square ( n -- n*n ) dup * ;
  #|VARIABLE x 10 x !
  #|\ comment
  #|.( hello) S" str" 0x1F 12 foo
  #|square IF ELSE THEN
  #|] [ ' square

///|
pub let sample_fortran : String =
  #|! comment
  #|program hello
  #|  implicit none
  #|  integer :: i = 0
  #|  real(8) :: x = 1.5d0
  #|  if (i .eq. 0 .and. x > 1) then
  #|    print *, 'Hello', "world"
  #|  end if
  #|  call sqrt(x)
  #|end program

///|
pub let sample_gas : String =
  #|# comment
  #|.section .text
  #|.globl main
  #|main:
  #|  movl $0x1F, %eax
  #|  pushq %rbp
  #|  /* block
  #|  */ call printf
  #|  .ascii "str\"ing"
  #|x = 5
  #|@ comment
  #|.syntax unified
  #|start:
  #|  mov r0, #10
  #|  ldr r1, =label
  #|  bx lr

///|
pub let sample_gherkin : String =
  #|@tag
  #|Feature: Login
  #|  As a user
  #|  Background:
  #|    Given a "user"
  #|  Scenario Outline: test <x>
  #|    When I enter <name>
  #|    Then I see
  #|      """
  #|      doc string
  #|      """
  #|    Examples:
  #|      | name | x |
  #|      | bob  | 1 |
  #|  # comment

///|
pub let sample_go : String =
  #|package main
  #|
  #|import "fmt"
  #|
  #|// comment
  #|func main() {
  #|	x := []int{1, 0x1F, 017, 3.5e2, .5}
  #|	switch y := x[0]; y {
  #|	case 1:
  #|		fmt.Println(`raw
  #|string`, 'c', "s\"")
  #|	default:
  #|		/* block */ return
  #|	}
  #|}

///|
pub let sample_groovy : String =
  #|// comment
  #|@Grab('x')
  #|class Foo {
  #|  def x = 1.5
  #|  String s = "hello ${name.toUpperCase()} $obj.prop"
  #|  def t = '''triple
  #|  quoted'''
  #|  def r = /regex/
  #|  def f(a) {
  #|    list.each { it ->
  #|      println it
  #|    }
  #|    return a
  #|  }
  #|  /* block */
  #|}

///|
pub let sample_haml : String =
  #|!!! 5
  #|%html{lang: "en"}
  #|  %head
  #|    %title= @title
  #|    :css
  #|      body { color: red; }
  #|  %body
  #|    -# silent comment
  #|    / html comment
  #|    #main.container{data: {id: 42}}
  #|      %h1.title Hello #{@name}!
  #|      - @items.each do |item|
  #|        %li= link_to item.name, item_path(item)
  #|      = render partial: 'footer'
  #|      %p{class: 'note', id: "n1"} Text with &amp; entity
  #|      :javascript
  #|        var x = 1;
  #|      %a(href="/x" title='y') Link
  #|      \= escaped equals
  #|

///|
pub let sample_handlebars : String =
  #|<div class="{{cls}}">
  #|  {{#each items as |i|}}<b>{{i}}</b>{{/each}}
  #|</div>
  #|{{#if a}}
  #|  {{! comment }} {{!-- long --}}
  #|  {{> partial name="x" n=1}}
  #|  {{{raw}}} {{else}} {{/if}}
  #|{{foo.bar baz true null 12}}

///|
pub let sample_haskell_literate : String =
  #|Some prose.
  #|> main = print 42
  #|More prose.
  #|> f x = x + 1

///|
pub let sample_haskell : String =
  #|-- comment
  #|{- block {- nested -} -}
  #|{-# LANGUAGE GADTs #-}
  #|module Main where
  #|import Data.List (sort)
  #|main :: IO ()
  #|main = do
  #|  let xs = [1, 0x1F, 0o17, 2.5e3] ++ map (*2) [3..5]
  #|  putStrLn "hello\n\
  #|  \world" >> print 'c'
  #|  M.foo x' `elem` ys

///|
pub let sample_haxe : String =
  #|package foo.bar;
  #|import haxe.ds.StringMap;
  #|using StringTools;
  #|#if js
  #|@:keep
  #|@:meta(a, b) class Main extends Base implements IFoo {
  #|  static inline var X:Int = 0x1F;
  #|  public var y(default, never):Float = -1.5e3;
  #|  /* block
  #|     comment */
  #|  public static function main():Void {
  #|    var a = [1, 2, 3], b = {x: 1, y: 'two'};
  #|    for (i in 0...10) {
  #|      trace("i=" + i);
  #|      a[i]++;
  #|    }
  #|    switch (a.length) {
  #|      case 1: return;
  #|      default:
  #|        throw new Error("x");
  #|    }
  #|    try { foo(); } catch (e:Dynamic) { trace(e); }
  #|    var r = ~/ab+c/gi;
  #|    if (a != null && !b.x) label: while (true) break;
  #|    cast(a, Array<Int>);
  #|    untyped __js__("x");
  #|    function inner(q:String, ?z) return q;
  #|  }
  #|}
  #|#end
  #|typedef T = { a:Int, b:String };

///|
pub let sample_hxml : String =
  #|# build file
  #|-cp src
  #|-main Main
  #|--next
  #|-D debug
  #|-js 'out file.js'
  #|--macro include('pkg')
  #|-lib 'unterminated

///|
pub let sample_htmlembedded : String =
  #|<!DOCTYPE html>
  #|<html>
  #|<head><title><%= title %></title></head>
  #|<body>
  #|  <%-- server comment --%>
  #|  <% for (var i = 0; i < items.length; i++) { %>
  #|    <li class="item"><%= items[i].name %></li>
  #|  <% } %>
  #|  <%@ page language="java" %>
  #|  <script>var y = "<%= value %>";</script>
  #|  <p>Plain &amp; text</p>
  #|</body>
  #|</html>
  #|

///|
pub let sample_ejs : String =
  #|<div>
  #|<%-- comment --%>
  #|<% if (x) { %>
  #|  <b><%= name + "s" %></b>
  #|<% } %>
  #|</div>

///|
pub let sample_erb : String =
  #|<p><%= @user.name %></p>
  #|<% 3.times do |i| %>x<% end %>

///|
pub let sample_htmlmixed : String =
  #|<!doctype html>
  #|
  #|<meta charset="utf-8"/>
  #|<title>CodeMirror: Test Suite</title>
  #|<link rel=stylesheet href="../.repos/codemirror5/doc/docs.css">
  #|
  #|<link rel="stylesheet" href="../css/codemirror.css">
  #|<link rel="stylesheet" href="../.repos/codemirror5/test/mode_test.css">
  #|<script>
  #|  var errored = []
  #|  window.onerror = function(e) { errored.push(e) }
  #|</script>
  #|
  #|<script src="../demo/load-debug.js"></script>
  #|<script src="../debug-build.js" data-program="bundle"></script>
  #|<script src="../.repos/codemirror5/mode/meta.js"></script>
  #|<script src="../.repos/codemirror5/addon/mode/overlay.js"></script>
  #|<script src="../.repos/codemirror5/addon/mode/multiplex.js"></script>
  #|<script src="../.repos/codemirror5/addon/search/searchcursor.js"></script>
  #|<script src="../.repos/codemirror5/addon/dialog/dialog.js"></script>
  #|<script src="../.repos/codemirror5/addon/edit/matchbrackets.js"></script>
  #|<script src="../.repos/codemirror5/addon/hint/sql-hint.js"></script>
  #|<script src="../.repos/codemirror5/addon/hint/xml-hint.js"></script>
  #|<script src="../.repos/codemirror5/addon/hint/html-hint.js"></script>
  #|<script src="../.repos/codemirror5/addon/comment/comment.js"></script>
  #|<script src="../.repos/codemirror5/addon/mode/simple.js"></script>
  #|<script src="../.repos/codemirror5/mode/css/css.js"></script>
  #|<script src="../.repos/codemirror5/mode/clike/clike.js"></script>
  #|<!-- clike must be after css or vim and sublime tests will fail -->
  #|<script src="../.repos/codemirror5/mode/clojure/clojure.js"></script>
  #|<script src="../.repos/codemirror5/mode/cypher/cypher.js"></script>
  #|<script src="../.repos/codemirror5/mode/d/d.js"></script>
  #|<script src="../.repos/codemirror5/mode/dockerfile/dockerfile.js"></script>
  #|<script src="../.repos/codemirror5/mode/gfm/gfm.js"></script>
  #|<script src="../.repos/codemirror5/mode/haml/haml.js"></script>
  #|<script src="../.repos/codemirror5/mode/htmlmixed/htmlmixed.js"></script>
  #|<script src="../.repos/codemirror5/mode/javascript/javascript.js"></script>
  #|<script src="../.repos/codemirror5/mode/jsx/jsx.js"></script>
  #|<script src="../.repos/codemirror5/mode/markdown/markdown.js"></script>
  #|<script src="../.repos/codemirror5/mode/php/php.js"></script>
  #|<script src="../.repos/codemirror5/mode/python/python.js"></script>
  #|<script src="../.repos/codemirror5/mode/powershell/powershell.js"></script>
  #|<script src="../.repos/codemirror5/mode/ruby/ruby.js"></script>
  #|<script src="../.repos/codemirror5/mode/sass/sass.js"></script>
  #|<script src="../.repos/codemirror5/mode/shell/shell.js"></script>
  #|<script src="../.repos/codemirror5/mode/slim/slim.js"></script>
  #|<script src="../.repos/codemirror5/mode/soy/soy.js"></script>
  #|<script src="../.repos/codemirror5/mode/sql/sql.js"></script>
  #|<script src="../.repos/codemirror5/mode/stex/stex.js"></script>
  #|<script src="../.repos/codemirror5/mode/swift/swift.js"></script>
  #|<script src="../.repos/codemirror5/mode/textile/textile.js"></script>
  #|<script src="../.repos/codemirror5/mode/verilog/verilog.js"></script>
  #|<script src="../.repos/codemirror5/mode/xml/xml.js"></script>
  #|<script src="../.repos/codemirror5/mode/xquery/xquery.js"></script>
  #|<script src="../.repos/codemirror5/keymap/emacs.js"></script>
  #|<script src="../.repos/codemirror5/keymap/sublime.js"></script>
  #|<script src="../.repos/codemirror5/keymap/vim.js"></script>
  #|<script src="../.repos/codemirror5/mode/rust/rust.js"></script>
  #|<script src="../.repos/codemirror5/mode/mscgen/mscgen.js"></script>
  #|<script src="../.repos/codemirror5/mode/dylan/dylan.js"></script>
  #|<script src="../.repos/codemirror5/mode/wast/wast.js"></script>
  #|
  #|<style>
  #|  .ok { color: #090; }
  #|  .fail { color: #e00; }
  #|  .error { color: #c90; }
  #|  .done { font-weight: bold; }
  #|  #progress {
  #|  background: #45d;
  #|  color: white;
  #|  text-shadow: 0 0 1px #45d, 0 0 2px #45d, 0 0 3px #45d;
  #|  font-weight: bold;
  #|  white-space: pre;
  #|  }
  #|  #testground {
  #|  visibility: hidden;
  #|  }
  #|  #testground.offscreen {
  #|  visibility: visible;
  #|  position: absolute;
  #|  left: -10000px;
  #|  top: -10000px;
  #|  }
  #|  .CodeMirror { border: 1px solid black; }
  #|</style>
  #|
  #|<div id=nav>
  #|  <a href="https://codemirror.net/5"><h1>CodeMirror</h1><img id=logo src="../doc/logo.png"></a>
  #|
  #|  <ul>
  #|    <li><a href="../index.html">Home</a>
  #|    <li><a href="../doc/manual.html">Manual</a>
  #|    <li><a href="https://code.haverbeke.berlin/codemirror/codemirror5">Code</a>
  #|  </ul>
  #|  <ul>
  #|    <li><a class=active href="#">Test suite</a>
  #|  </ul>
  #|</div>
  #|
  #|<article>
  #|  <h2>Test Suite</h2>
  #|
  #|    <p>A limited set of programmatic sanity tests for CodeMirror.</p>
  #|
  #|    <div style="border: 1px solid black; padding: 1px; max-width: 700px;">
  #|      <div style="width: 0px;" id=progress><div style="padding: 3px;">Ran <span id="progress_ran">0</span><span id="progress_total"> of 0</span> tests</div></div>
  #|    </div>
  #|    <p id=status>Please enable JavaScript...</p>
  #|    <div id=output></div>
  #|
  #|    <div id=testground></div>
  #|
  #|    <script src="../.repos/codemirror5/test/driver.js"></script>
  #|    <script src="../.repos/codemirror5/test/test.js"></script>
  #|    <script src="../.repos/codemirror5/test/doc_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/multi_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/contenteditable_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/scroll_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/comment_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/search_test.js"></script>
  #|    <script src="../.repos/codemirror5/test/mode_test.js"></script>
  #|
  #|    <script src="../.repos/codemirror5/mode/clike/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/clojure/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/css/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/css/gss_test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/css/scss_test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/css/less_test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/cypher/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/d/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/dockerfile/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/gfm/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/haml/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/javascript/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/jsx/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/markdown/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/php/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/powershell/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/ruby/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/sass/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/shell/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/slim/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/soy/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/stex/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/swift/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/textile/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/verilog/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/xml/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/xquery/test.js"></script>
  #|    <script src="../.repos/codemirror5/mode/python/test.js"></script>
  #|

///|
pub let sample_http : String =
  #|POST /path?q=1 HTTP/1.1
  #|Host: example.com
  #|  continued
  #|bad header
  #|Content-Type: text/plain
  #|
  #|body text here
  #|HTTP/1.1 404 Not Found
  #|X: y

///|
pub let sample_idl : String =
  #|; comment
  #|pro hello, x
  #|  print, 'Hello ''world''', "dq"
  #|  y = sin(x) + 1.5e3 - 0x1F
  #|  if x gt 0 and y ne 2 then begin
  #|    plot, x
  #|  endif
  #|end

///|
pub let sample_javascript : String =
  #|// Headless run of the test pages, for CI (needs `playwright` and a built
  #|// bundle; upstream CodeMirror 5 checked out in .repos/codemirror5).
  #|//
  #|//  1. The upstream test suite on test/baseline.html (upstream itself),
  #|//     test/native.html (native modes and addons) and test/index.html
  #|//     (upstream JS modes/addons on the MoonBit core). The port's pages may
  #|//     only fail tests that upstream also fails in the same browser.
  #|//  2. The addon scenarios of test/addon_cases.js, on native.html and on
  #|//     baseline.html (with upstream's addon scripts); the transcripts must
  #|//     match. Mismatching cases are retried once on fresh pages, since a few
  #|//     depend on timers.
  #|//  3. Build the release Pages demo and exercise its editable examples.
  #|import { chromium } from "playwright"
  #|import { existsSync } from "node:fs"
  #|import { execFileSync, spawn } from "node:child_process"
  #|import { readdir } from "node:fs/promises"
  #|import { checkPagesDemo } from "./pages.test.mjs"
  #|
  #|// The test pages load the debug bundle; build it, so they never run a stale one.
  #|execFileSync("moon", ["build", "--target", "js"], { stdio: "inherit" })
  #|execFileSync("./site/build.sh", { stdio: "inherit" })
  #|const port = 8765
  #|const base = `http://localhost:${port}/test/`
  #|const server = spawn("python3", ["-m", "http.server", String(port)], { stdio: "ignore" })
  #|const sleep = ms => new Promise(r => setTimeout(r, ms))
  #|await sleep(1500)
  #|// PW_CHANNEL=chrome uses an installed Chrome instead of Playwright's Chromium.
  #|const browser = await chromium.launch(process.env.PW_CHANNEL ? { channel: process.env.PW_CHANNEL } : {})
  #|let ok = true
  #|
  #|async function newPage(url) {
  #|  const page = await browser.newPage({ viewport: { width: 1280, height: 1000 } })
  #|  page.on("pageerror", e => console.log(`  [${url}] page error: ${e.message}`))
  #|  await page.goto(base + url)
  #|  return page
  #|}
  #|
  #|async function suite(name) {
  #|  const page = await newPage(name)
  #|  await page.waitForFunction(() => window.done === true, null, { timeout: 15 * 60 * 1000, polling: 1000 })
  #|  const r = await page.evaluate(() => ({
  #|    status: document.getElementById("status").textContent,
  #|    total: tests.length,
  #|    failures: [...document.querySelectorAll("#output dt")]
  #|      .filter(dt => /fail|error/.test(dt.className)).map(dt => dt.textContent)
  #|  }))
  #|  await page.close()
  #|  console.log(`${name}: ${r.total} tests, ${r.status}`)
  #|  for (const f of r.failures) console.log(`  failed: ${f}`)
  #|  return r
  #|}
  #|
  #|const baseline = await suite("baseline.html")
  #|for (const name of ["native.html", "index.html"]) {
  #|  const r = await suite(name)
  #|  const extra = r.failures.filter(f => !baseline.failures.includes(f))
  #|  if (r.total != baseline.total) { console.log(`  ${name}: ran ${r.total} tests, baseline ran ${baseline.total}`); ok = false }
  #|  if (extra.length) { console.log(`  ${name}: failures not in baseline: ${extra.join(", ")}`); ok = false }
  #|}
  #|
  #|const modeFixtures = (await readdir(new URL("./portable_modes/", import.meta.url)))
  #|  .filter(file => file.endsWith(".js")).sort().map(file => "portable_modes/" + file)
  #|
  #|async function addonTranscript(url, names) {
  #|  // The hash filter keeps the page's own test suite from running.
  #|  const page = await newPage(url + "#__none__")
  #|  const results = await page.evaluate(async ({names, modeFixtures}) => {
  #|    for (const f of ["compare_tokens.js", "addon_cases.js", "command_cases.js", ...modeFixtures])
  #|      (0, eval)(await (await fetch("/test/" + f + "?" + Date.now())).text())
  #|    if (location.pathname.endsWith("baseline.html")) await loadUpstream(ADDON_UPSTREAM)
  #|    return runAddonCaseResults(names)
  #|  }, {names, modeFixtures})
  #|  await page.close()
  #|  return new Map(results.map(row => [row.name, row]))
  #|}
  #|
  #|let native = await addonTranscript("native.html")
  #|let upstream = await addonTranscript("baseline.html")
  #|function differs(name) {
  #|  const a = native.get(name), b = upstream.get(name)
  #|  return !a || !b || a.error !== undefined || b.error !== undefined || a.output !== b.output
  #|}
  #|function describe(row) {
  #|  if (!row) return "(missing)"
  #|  return (row.error === undefined ? row.output : "ERROR " + row.error).slice(0, 2000)
  #|}
  #|let diff = [...new Set([...upstream.keys(), ...native.keys()])].filter(differs)
  #|console.log(`addon cases: ${upstream.size} on baseline, ${native.size} native, ${diff.length} differing`)
  #|if (diff.length) {
  #|  console.log(`  retrying: ${diff.join(", ")}`)
  #|  native = await addonTranscript("native.html", diff)
  #|  upstream = await addonTranscript("baseline.html", diff)
  #|  diff = diff.filter(differs)
  #|  for (const k of diff) {
  #|    console.log(`  native  : ${describe(native.get(k))}`)
  #|    console.log(`  upstream: ${describe(upstream.get(k))}`)
  #|    ok = false
  #|  }
  #|}
  #|if (native.size == 0) ok = false
  #|
  #|// JS Slim can pass a negative cursor to a MoonBit mode on tab-indented lines.
  #|const mixedPage = await newPage("native.html#__none__")
  #|for (const name of ["markdown", "slim"])
  #|  await mixedPage.addScriptTag({url: "/.repos/codemirror5/mode/" + name + "/" + name + ".js"})
  #|await mixedPage.evaluate(() => {
  #|  for (const lines of [["css:", "    a", "\tx"], ["markdown:", "    ~~~cmake", "\tmessage(1)"]]) {
  #|    const mode = CodeMirror.getMode({tabSize: 4, indentUnit: 2}, "slim")
  #|    const state = CodeMirror.startState(mode)
  #|    for (const line of lines) {
  #|      const stream = new CodeMirror.StringStream(line, 4)
  #|      while (!stream.eol()) {
  #|        mode.token(stream, state)
  #|        if (stream.pos <= stream.start || stream.pos > line.length)
  #|          throw new Error("JS Slim returned an invalid token range on " + line)
  #|        stream.start = stream.pos
  #|      }
  #|    }
  #|  }
  #|})
  #|await mixedPage.close()
  #|
  #|// A JS caller can leave start behind the buffer after advancing pos to zero.
  #|// The native overlay rewinds to start before invoking Brainfuck.
  #|const overlayPage = await newPage("native.html#__none__")
  #|await overlayPage.evaluate(() => {
  #|  const mode = CodeMirror.overlayMode(CodeMirror.getMode({}, "text/plain"),
  #|    CodeMirror.getMode({}, "brainfuck"))
  #|  const stream = new CodeMirror.StringStream("+", 4)
  #|  stream.start = -1
  #|  const style = mode.token(stream, CodeMirror.startState(mode))
  #|  if (style !== "keyword" || stream.pos !== 1) throw new Error("Invalid overlay span")
  #|})
  #|await overlayPage.close()
  #|
  #|try {
  #|  const demo = await newPage(existsSync("editor/moon.mod") ? "../editor/demo/index.html?workspace" : "../demo/index.html")
  #|  await demo.locator("#editor .CodeMirror").waitFor()
  #|  await demo.close()
  #|  await checkPagesDemo(browser, new URL("../_site/", base).href)
  #|  console.log("GitHub Pages demo: OK")
  #|} catch (error) {
  #|  console.error(error)
  #|  ok = false
  #|}
  #|
  #|await browser.close()
  #|server.kill()
  #|console.log(ok ? "OK" : "FAILED")
  #|process.exit(ok ? 0 : 1)
  #|
  #|// Tokenizes sample texts with every given MIME type and returns a compact
  #|// transcript, for comparing native modes against upstream (test/baseline.html).
  #|window.tokenTranscript = function(mimes, text) {
  #|  var out = []
  #|  for (var mi = 0; mi < mimes.length; mi++) {
  #|    var mode = CodeMirror.getMode({indentUnit: 2, tabSize: 4}, mimes[mi])
  #|    var state = CodeMirror.startState(mode)
  #|    var lines = text.split("\n")
  #|    out.push("## " + mimes[mi])
  #|    for (var i = 0; i < lines.length; i++) {
  #|      var line = lines[i], toks = []
  #|      if (line == "" && mode.blankLine) mode.blankLine(state)
  #|      var stream = new CodeMirror.StringStream(line, 4, {lookAhead: function(n) { return lines[i + n] }})
  #|      while (!stream.eol()) {
  #|        var style = mode.token(stream, state)
  #|        toks.push(stream.current() + "|" + style)
  #|        stream.start = stream.pos
  #|      }
  #|      var ind = mode.indent ? mode.indent(state, "", "") : null
  #|      var next = (lines[i + 1] || "").replace(/^\s+/, "")
  #|      var ind2 = mode.indent && next ? mode.indent(state, next, lines[i + 1]) : null
  #|      out.push(toks.join(" ") + "  @" + (ind === CodeMirror.Pass ? "P" : ind) + "/" + (ind2 === CodeMirror.Pass ? "P" : ind2))
  #|    }
  #|  }
  #|  return out.join("\n")
  #|}
  #|
  #|// Load upstream scripts (paths relative to .repos/codemirror5/), in order.
  #|window.loadUpstream = async function(paths) {
  #|  for (const p of paths) {
  #|    await new Promise((resolve, reject) => {
  #|      const s = document.createElement("script")
  #|      s.src = "/.repos/codemirror5/" + p
  #|      s.onload = resolve
  #|      s.onerror = reject
  #|      document.head.appendChild(s)
  #|    })
  #|  }
  #|}
  #|
  #|// Compare a transcript with one saved under `key` (by the other page).
  #|window.diffTranscript = function(key, t) {
  #|  const saved = localStorage.getItem(key)
  #|  if (saved == null) { localStorage.setItem(key, t); return "saved " + t.length }
  #|  localStorage.removeItem(key)
  #|  const a = t.replace(/\|undefined/g, "|null").split("\n"), b = saved.replace(/\|undefined/g, "|null").split("\n")
  #|  const diffs = []
  #|  for (let i = 0; i < Math.max(a.length, b.length); i++)
  #|    if (a[i] !== b[i]) diffs.push("this : " + a[i] + "\nsaved: " + b[i])
  #|  return diffs.length ? diffs.length + " diffs\n" + diffs.slice(0, 5).join("\n\n") : "identical (" + a.length + " lines)"
  #|}
  #|
  #|// items: [spec, sampleKey] pairs.
  #|window.transcriptOf = function(items) {
  #|  return items.map(([spec, key]) => tokenTranscript([spec], SAMPLES[key])).join("\n")
  #|}
  #|
  #|

///|
pub let sample_typescript : String =
  #|// TypeScript sample
  #|import type { Readable } from "node:stream";
  #|export interface Shape { readonly kind: "circle" | "square"; area(): number }
  #|type Maybe<T> = T | null | undefined;
  #|enum Color { Red = 0x1F, Green, Blue = "blue" }
  #|abstract class Base<T extends object = {}> implements Shape {
  #|  readonly kind = "circle" as const;
  #|  private static count?: number;
  #|  constructor(protected value: T) {}
  #|  abstract area(): number;
  #|}
  #|export default class Circle extends Base<{ r: number }> {
  #|  @memo area(): number { return Math.PI * this.value.r ** 2; }
  #|}
  #|function assert(x: unknown): asserts x is string {}
  #|const tpl = `area: ${new Circle({ r: 1.5e3 }).area()} and ${`nested ${1}`}`;
  #|let re = /ab+c/gi, n = 10n, big = 1_000_000;
  #|declare module "x" { export const y: number; }
  #|for await (const chunk of stream as Readable) { console.log(chunk?.length ?? 0); }
  #|/* block
  #|   comment */
  #|

///|
pub let sample_json : String =
  #|{
  #|  "name": "demo",
  #|  "version": "1.0.0",
  #|  "private": true,
  #|  "count": 42,
  #|  "ratio": -1.5e-3,
  #|  "nothing": null,
  #|  "tags": ["a", "b\n\"c\"", "\u00e9"],
  #|  "nested": { "deep": { "array": [1, 2, [3, {}]] } },
  #|  "empty": []
  #|}
  #|

///|
pub let sample_jsonld : String =
  #|{
  #|  "@context": {
  #|    "@vocab": "http://schema.org/",
  #|    "name": "http://schema.org/name",
  #|    "knows": { "@id": "http://schema.org/knows", "@type": "@id" }
  #|  },
  #|  "@id": "http://example.com/alice",
  #|  "@type": "Person",
  #|  "name": "Alice",
  #|  "knows": ["http://example.com/bob"],
  #|  "age": 30
  #|}
  #|

///|
pub let sample_jinja2 : String =
  #|{# comment #}
  #|{% for item in items if item.ok %}
  #|  {{ item.name|upper ~ "!" }} {{ x[0] + (y * 2) }}
  #|{%- endfor %}
  #|# if x == 1
  #|## line comment
  #|{{ true and 1.5 }}

///|
pub let sample_jsx : String =
  #|// JSX sample
  #|import React, { useState } from "react";
  #|export function Counter({ initial = 0, label }) {
  #|  const [count, setCount] = useState(initial);
  #|  return (
  #|    <div className="counter" data-count={count}>
  #|      {/* JSX comment */}
  #|      <h1>{label ?? "Count"}: {count}</h1>
  #|      <button onClick={() => setCount(c => c + 1)} disabled={count > 10}>
  #|        Increment &amp; go
  #|      </button>
  #|      {count % 2 === 0 ? <Even n={count} /> : <span>odd</span>}
  #|      <>
  #|        <Child.Item key="x" {...props} />
  #|      </>
  #|    </div>
  #|  );
  #|}
  #|

///|
pub let sample_tsx : String =
  #|// TSX sample
  #|import * as React from "react";
  #|interface Props { items: string[]; onPick?: (s: string) => void }
  #|export const List: React.FC<Props> = ({ items, onPick }: Props) => {
  #|  const sorted = React.useMemo<string[]>(() => [...items].sort(), [items]);
  #|  return (
  #|    <ul role="list">
  #|      {sorted.map((item, i) => (
  #|        <li key={i} onClick={() => onPick?.(item)}>{item as string}</li>
  #|      ))}
  #|    </ul>
  #|  );
  #|};
  #|function generic<T,>(x: T): T { return x; }
  #|

///|
pub let sample_julia : String =
  #|# comment
  #|#= block #= nested =# =#
  #|function f(x::Int64, y)
  #|  a = [1, 2.5e3, 0x1F, 3im]
  #|  s = "str $x" * """triple"""
  #|  c = 'c'; d = '\u0041'
  #|  for i in 1:10
  #|    @show a[end] :sym
  #|  end
  #|  return x'
  #|end
  #|struct Foo{T} <: Bar end

///|
pub let sample_livescript : String =
  #|# comment
  #|/* doc
  #| comment */
  #|require! fs
  #|add = (x, y) -> x + y
  #|class Foo extends Bar
  #|  constructor: (@name) ->
  #|    super ...
  #|  greet: ->
  #|    "Hello #{@name}"
  #|list = [1 to 10] |> map (* 2) |> filter even
  #|obj = {a: 1, b: 'two', c: yes, d: void}
  #|if x is not y then z else w
  #|for own k, v of obj
  #|  console.log k, v
  #|words = <[ foo bar baz ]>
  #|re = /ab+c/gi
  #|here = //
  #|  ab # comment
  #|  c //g
  #|s = '''
  #|  doc string
  #|'''
  #|t = """multi
  #|  line"""
  #|n = 0xFF + 16rFF + 1_000.5e3
  #|js = `alert(1)`
  #|x = \word
  #|Math.max it
  #|try
  #|  throw new Error
  #|catch e
  #|  e.message?.length
  #|let
  #|  a = 1
  #|package private

///|
pub let sample_lua : String =
  #|-- comment
  #|--[==[ long
  #|comment ]==]
  #|local function f(a, ...)
  #|  local s = [[raw
  #|string]] .. "esc\"q" .. 'x'
  #|  if a then
  #|    return math.floor(a + 1.5e3)
  #|  elseif b do
  #|  end
  #|  t = { 1, 2 }
  #|end
  #|print(string.format("%d", 0x10))

///|
pub let sample_markdown : String =
  #|# CodeMirror language modes for MoonBit
  #|
  #|This module highlights source in 121 language modes on JavaScript, Native,
  #|and Wasm-GC. To select a mode by name, import the root package in `moon.pkg`.
  #|
  #|```moonbit
  #|import {
  #|  "bobzhang/codemirror-lang" @highlight,
  #|}
  #|```
  #|
  #|```moonbit
  #|let lines = @highlight.tokenize("Go", "package main\r\n").unwrap()
  #|let first = lines[0][0] // offsets 0..7, style Some("keyword")
  #|```
  #|
  #|Use any directory name under `modes/` or one of the language aliases in
  #|the [lookup table](highlight.mbt). For example, `ts` selects TypeScript,
  #|`erb` selects HTML with Ruby, and `rpm-changes` selects the RPM changelog
  #|format. Names are ASCII case-insensitive. An unknown name returns `None`.
  #|Each line has an array of spans with a style and half-open UTF-16 offsets.
  #|A trailing line break produces a final empty array.
  #|
  #|For a specific mode, import its package directly. For example, import
  #|`bobzhang/codemirror-lang/modes/diff` for unified diffs.
  #|
  #|```moonbit
  #|let lines = @diff.tokenize("+hello\r\n")
  #|let first = lines[0][0] // offsets 0..6, style Some("positive")
  #|```
  #|
  #|The [Go mode](modes/go/README.mbt.md) provides incremental highlighting and
  #|indentation through `bobzhang/codemirror-lang/modes/go`. Its `tokenize_spans`
  #|function returns the same span type as the diff mode.
  #|
  #|## Enum constructors in existing editor packages
  #|
  #|A re-exported enum keeps its type identity. When using an existing editor
  #|package, include the enum name in expressions and patterns. For example,
  #|change `@javascript.TypeScript` to `@javascript.Dialect::TypeScript`.
  #|Values can be passed directly to the corresponding language-library API.
  #|The same rule applies to `@css.KeywordGroup`.
  #|
  #|# CodeMirror 5 in MoonBit
  #|
  #|[![CI](https://github.com/bobzhang/codemirror.mbt/actions/workflows/ci.yml/badge.svg)](https://github.com/bobzhang/codemirror.mbt/actions/workflows/ci.yml)
  #|
  #|A port of [CodeMirror 5](https://codemirror.net/5/) (v5.65.21) to
  #|[MoonBit](https://www.moonbitlang.com/), compiled with MoonBit's JavaScript
  #|backend. The editor core is a faithful, file-by-file translation of
  #|`src/` from the upstream repository, and runs in the browser.
  #|
  #|Try the editor in your browser with 23 editable examples, all themes and
  #|the main addons. The examples include MoonBit, Pug, Vue and Markdown with
  #|YAML front matter. [Live demo](https://bobzhang.github.io/codemirror.mbt/)
  #|
  #|## Status
  #|
  #|- **Editor core: complete.** Document model (B-tree of lines, marked text,
  #|  bookmarks, line widgets, linked documents, undo history), highlighting
  #|  engine, display (viewport rendering, measurement, bidi text, line
  #|  wrapping, gutters, scrollbars), both input styles (hidden textarea and
  #|  contenteditable), keymaps, commands, mouse/touch/drag-and-drop handling.
  #|- **JavaScript-compatible API** (`jsapi` + `bundle`): a drop-in replacement
  #|  for upstream's `lib/codemirror.js` (`window.CodeMirror`). Upstream modes,
  #|  addons and keymaps written in JavaScript run unmodified on top of the
  #|  MoonBit core.
  #|- **Native MoonBit modes** (120 of upstream's 121, in `editor/modes/`):
  #|  `apl`, `asciiarmor`, `asn1`, `asterisk`, `brainfuck`, `clike`, `clojure`, `cmake`, `cobol`, `coffeescript`, `commonlisp`, `crystal`, `css`, `cypher`, `d`, `diff`, `django`, `dockerfile`, `dtd`, `dylan`, `ebnf`, `ecl`, `eiffel`, `elm`, `erlang`, `factor`, `fcl`, `forth`, `fortran`, `gas`, `gfm`, `gherkin`, `go`, `groovy`, `haml`, `handlebars`, `haskell`, `haskell-literate`, `haxe`, `htmlembedded`, `htmlmixed`, `http`, `idl`, `javascript`, `jinja2`, `jsx`, `julia`, `livescript`, `lua`, `markdown`, `mathematica`, `mbox`, `mirc`, `mllike`, `modelica`, `mscgen`, `mumps`, `nginx`, `nsis`, `ntriples`, `octave`, `oz`, `pascal`, `pegjs`, `perl`, `php`, `pig`, `powershell`, `properties`, `protobuf`, `pug`, `puppet`, `python`, `q`, `r`, `rpm`, `rst`, `ruby`, `rust`, `sas`, `sass`, `scheme`, `shell`, `sieve`, `slim`, `smalltalk`, `smarty`, `solr`, `soy`, `sparql`, `spreadsheet`, `sql`, `stex`, `stylus`, `swift`, `tcl`, `textile`, `tiddlywiki`, `tiki`, `toml`, `tornado`, `troff`, `ttcn`, `ttcn-cfg`, `turtle`, `twig`, `vb`, `vbscript`, `velocity`, `verilog`, `vhdl`, `vue`, `wast`, `webidl`, `xml`, `xquery`, `yacas`, `yaml`, `yaml-frontmatter`, `z80`.
  #|  Notes: `clike` covers C, C++, Java, C#, Scala, Kotlin, GLSL, nesC,
  #|  Objective-C/C++, Squirrel, Ceylon, PHP and Dart, and accepts JavaScript hooks
  #|  (as upstream's Dart mode uses them). `sql` covers all 14 dialects. The
  #|  bundled editor and standalone callers share the MoonBit tokenizers. The
  #|  browser demo loads these bundled modes. The pinned upstream JavaScript
  #|  modes serve as a regression reference.
  #|- **A MoonBit mode** (`editor/modes/moonbit`, MIME `text/x-moonbit`), which isn't
  #|  part of upstream. Its editor and standalone tokenizers share the MoonBit
  #|  implementation on JS, Native, and Wasm GC. It recognizes keywords, types,
  #|  definitions, labelled arguments (`x~`, `y?`), `@pkg` qualifiers,
  #|  attributes, numbers, `//` and `///|` comments, strings with nested `\{...}`
  #|  interpolation, and `#|` / `$|` multiline strings. Indentation follows
  #|  brackets, with folding, comment toggling and bracket closing configured.
  #|- **Native MoonBit addons** (all of upstream's `addon/` scripts, in
  #|  `addon/<group>/`): `comment` (comment, continuecomment), `dialog`,
  #|  `display` (autorefresh, fullscreen, panel, placeholder, rulers), `edit`
  #|  (closebrackets, closetag, continuelist, matchbrackets, matchtags,
  #|  trailingspace), `fold` (foldcode, foldgutter, brace/comment/indent/markdown/xml
  #|  folding), `hint` (show-hint, anyword, css, html, javascript, sql, xml),
  #|  `lint` (lint plus the javascript, css, html, json, yaml and coffeescript
  #|  linter wrappers), `merge`, `mode` (overlay, multiplex, simple, loadmode),
  #|  `runmode` (runmode, colorize), `scroll` (annotatescrollbar, scrollpastend,
  #|  simplescrollbars), `search` (search, searchcursor, jump-to-line,
  #|  match-highlighter, matchesonscrollbar), `selection` (active-line,
  #|  mark-selection, selection-pointer), `tern` and `wrap` (hardwrap). Each one
  #|  registers the same options, commands, helpers and `CodeMirror.*` functions
  #|  as its upstream script, so JavaScript code using them is unchanged.
  #|  External libraries stay external: lint wraps JSHint, CSSLint and so on,
  #|  merge uses `diff_match_patch`, and tern uses the Tern server.
  #|  `addon/tern/worker.js` stays a plain script: it runs Tern in a Web Worker
  #|  and never touches CodeMirror.
  #|- **Overlays and multiplexing:** `@mode.overlay_mode` and
  #|  `@mode.multiplexing_mode` are native ports of `addon/mode/overlay.js` and
  #|  `addon/mode/multiplex.js`.
  #|- **Simple modes:** `mode/simple` is a native port of `addon/mode/simple.js`
  #|  (state machines of regexp rules, nested modes, indentation).
  #|- **Themes:** all 65 upstream themes (`css/theme/`).
  #|
  #|### Verification
  #|
  #|The upstream test suite (`test/index.html`, 1485 tests covering the core,
  #|documents, multiple selections, contenteditable, scrolling, comments,
  #|search, keymaps, addons and ~40 modes) runs against this port:
  #|
  #|| Page | What runs | Result |
  #|| --- | --- | --- |
  #|| `test/index.html` | MoonBit core + upstream JS modes/addons | 1481 / 1485 |
  #|| `test/native.html` | MoonBit core + native MoonBit modes and addons | 1481 / 1485 |
  #|| `test/baseline.html` | upstream CodeMirror itself (from `src/`) | 1481 / 1485 |
  #|
  #|The four failures (`core_move_bidi_*` ×2, `core_issue_4878`,
  #|`scroll_movedown_resize`) are identical for upstream CodeMirror in the same
  #|browser, i.e. they are environment-dependent, not port regressions.
  #|
  #|Beyond the upstream suite, `test/addon_cases.js` drives every native addon
  #|through scripted scenarios (typing, commands, dialogs, hints, folding,
  #|merge views, a fake Tern server, ...) and records the results. Running it on
  #|`test/native.html` and on `test/baseline.html` (which loads upstream's addon
  #|scripts) and comparing the two transcripts with `diffTranscript` gives
  #|identical output.
  #|
  #|`test/ci.mjs` runs all of this headless with Playwright (CI does so on
  #|every push): the port's pages may only fail tests that upstream also fails,
  #|and the addon transcripts must match.
  #|
  #|### Markdown tokenization
  #|
  #|The editor resolves fenced languages synchronously from the registered modes
  #|when it reads an opening fence. Standalone Markdown includes JavaScript,
  #|TypeScript, JSON, JSON-LD, CSS dialects and HTML. Pass `resolve_fence` to
  #|`@markdown.State::new` to supply a stateful tokenizer for another language.
  #|An unknown language receives Markdown’s code style. Emphasis uses the
  #|punctuation ranges from the pinned CodeMirror 5.65.21 Markdown mode, which
  #|examines a single UTF-16 code unit on either side of the delimiter.
  #|
  #|### Known differences
  #|
  #|- **Unicode line separators in TOML strings.** The tokenizer consumes U+2028
  #|  and U+2029 inside a quoted string. The upstream scanner can stall when it
  #|  starts a string chunk on either character.
  #|
  #|- **Markdown closing fences.** A closing fence starts at the logical line
  #|  indentation, up to three columns beyond the current list indentation. Each
  #|  indentation space counts as one column and each tab counts as four,
  #|  regardless of the tab’s position.
  #|  Inside a `~~~javascript` block, `x;~~~` stays JavaScript, so the following
  #|  `*after*` is still JavaScript. CodeMirror 5 can close the block after the
  #|  semicolon and highlight `after` as Markdown emphasis.
  #|
  #|- **Incomplete troff color escapes.** While typing `\m[red`, the tokenizer
  #|  highlights the unfinished escape through the end of the line. CodeMirror 5
  #|  stops after the first character of the unclosed color name.
  #|
  #|- **IDL names and operators.** The IDL tokenizer looks up whole identifiers.
  #|

///|
pub let sample_mathematica : String = "(* comment (* nested *) *)\nf[x_] := x^2 + 1.5`10*^3\nIn[1] Out[2]\nf::usage = \"doc\"\nmsg::err\ng[a_Integer, b__] := Module[{y}, #1 & /@ {a, b}]\n\\[Gamma] 2^^101 $Version` "

///|
pub let sample_mbox : String =
  #|From user@example.com Mon Jan 1 00:00:00 2017
  #|From: Me <me@example.com>
  #|Subject: Hello
  #|  folded
  #|X-Custom: value
  #|To: a@b.c
  #|
  #|Body text

///|
pub let sample_mirc : String =
  #|; comment
  #|alias test {
  #|  var %x = $nick
  #|  if ($me == %x) { echo -a hi }
  #|  /* block */
  #|  ;(( unparsed )) ;
  #|  \n 12.5 $calc(1+2) "q
  #|}

///|
pub let sample_mllike : String =
  #|(* comment (* nested *) *)
  #|let rec fact n = if n = 0 then 1 else n * fact (n - 1)
  #|type t = { x : int; mutable y : float }
  #|let s = "str\"ing" and q = {|long
  #|string|}
  #|match x with `Tag -> ~label ?opt 0x1F 0b101 1.5e3 | _ -> raise Not_found

///|
pub let sample_fsharp : String =
  #|// comment
  #|let x = 42 // trailing
  #|member this.F() = async { return! g() }
  #|List.map (fun x -> x + 1)

///|
pub let sample_modelica : String =
  #|// comment
  #|model Foo "doc"
  #|  parameter Real x = 1.5e3;
  #|  Integer 'quoted id';
  #|  /* block */
  #|equation
  #|  der(x) := -x .* 2 <> 3;
  #|end Foo;

///|
pub let sample_moonbit : String =
  #|///|
  #|/// An immutable source line shared by an outer language and its embedded
  #|/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
  #|/// column and indentation, after tabs expand from the physical column zero.
  #|pub struct Line {
  #|  text : String
  #|  start : Int32
  #|  priv offset : Int32
  #|  priv origin_column : Int32
  #|  priv indentation_end : Int32
  #|  priv columns : Columns
  #|}
  #|
  #|///|
  #|priv struct Columns {
  #|  text : String
  #|  tab_size : Int32
  #|  mut block_comments : (Int32, Map[Int32, Int32])?
  #|  mut space_run : (Int32, Int32)
  #|  mut searches : Map[(String, Bool), DelimiterHits]?
  #|  mut backslashes : @sorted_map.SortedMap[Int32, Int32]?
  #|  mut scanned : Int32
  #|  // Physical offset after each tab and the extra width accumulated there.
  #|  tabs : Array[(Int32, Int32)]
  #|}
  #|
  #|///|
  #|/// Compute a physical column. A clipped or negative offset outside the line
  #|/// has one column per additional code unit, as in an editor StringStream.
  #|fn Columns::at(self : Columns, offset : Int32) -> Int32 {
  #|  let end = offset.clamp(min=0, max=self.text.length())
  #|  let size = if self.tab_size == 0 { 8 } else { self.tab_size }
  #|  let mut extra = self.tabs.last().map(t => t.1).unwrap_or(0)
  #|  if end > self.scanned {
  #|    for i in self.scanned..<end {
  #|      if self.text[i] == '\t' {
  #|        extra += size - (i + extra) % size - 1
  #|        self.tabs.push((i + 1, extra))
  #|      }
  #|    }
  #|    self.scanned = end
  #|  } else if self.tabs.last() is Some(last) && end < last.0 {
  #|    extra = match self.tabs.binary_search_by(t => t.0.compare(end)) {
  #|      Ok(i) => self.tabs[i].1
  #|      Err(i) => if i == 0 { 0 } else { self.tabs[i - 1].1 }
  #|    }
  #|  }
  #|  offset + extra
  #|}
  #|
  #|///|
  #|/// The optional virtual start is a signed UTF-16 offset. Embedding modes
  #|/// can place it outside a short line. Each unit beyond either end has width one.
  #|pub fn Line::new(
  #|  text : String,
  #|  tab_size~ : Int32 = 8,
  #|  start~ : Int32 = 0,
  #|) -> Line {
  #|  let columns : Columns = {
  #|    text,
  #|    tab_size,
  #|    block_comments: None,
  #|    space_run: (0, 0),
  #|    searches: None,
  #|    backslashes: None,
  #|    scanned: 0,
  #|    tabs: [],
  #|  }
  #|  {
  #|    text,
  #|    start,
  #|    offset: 0,
  #|    origin_column: columns.at(start),
  #|    indentation_end: whitespace_end(text, 0),
  #|    columns,
  #|  }
  #|}
  #|
  #|///|
  #|/// The visual width of this line's leading ECMAScript whitespace.
  #|pub fn Line::indentation(self : Line) -> Int32 {
  #|  self.columns.at(self.indentation_end) - self.origin_column
  #|}
  #|
  #|///|
  #|fn Line::physical_offset(self : Line, offset : Int32) -> Int32 {
  #|  self.offset + offset.clamp(min=-self.offset, max=self.text.length())
  #|}
  #|
  #|///|
  #|/// The visual column of a UTF-16 offset. Embedded fragments share the physical
  #|/// tab index, including when an outer mode alternates between virtual origins.
  #|pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  #|  self.columns.at(self.physical_offset(offset)) - self.origin_column
  #|}
  #|
  #|///|
  #|/// Read an embedded fragment with local offsets, inherited indentation
  #|/// and the same physical tab stops.
  #|pub fn Line::segment(self : Line, from : Int32, to : Int32) -> Line {
  #|  self.fragment(from, to, None)
  #|}
  #|
  #|///|
  #|/// Read an embedded fragment with a virtual start relative to this source.
  #|/// Code units beyond its visible end each have width one.
  #|pub fn Line::segment_with_start(
  #|  self : Line,
  #|  from : Int32,
  #|  to : Int32,
  #|  start : Int32,
  #|) -> Line {
  #|  self.fragment(from, to, Some(start))
  #|}
  #|
  #|///|
  #|fn Line::fragment(
  #|  self : Line,
  #|  from : Int32,
  #|  to : Int32,
  #|  start : Int32?,
  #|) -> Line {
  #|  let view = self.text.clamped_view(start=from, end=to)
  #|  let from = view.start_offset()
  #|  let end = self.offset + from + view.length()
  #|  let (origin, indent_end) = match start {
  #|    None => {
  #|      let limit = end - self.offset
  #|      let origin = if self.start > limit {
  #|        self.columns.at(end) + (self.start - limit)
  #|      } else {
  #|        self.origin_column
  #|      }
  #|      (origin, self.indentation_end.min(end))
  #|    }
  #|    Some(start) => {
  #|      let limit = end - self.offset
  #|      let origin = if start <= limit {
  #|        self.columns.at(self.offset + start)
  #|      } else {
  #|        self.columns.at(end) + (start - limit)
  #|      }
  #|      (origin, self.indentation_end.min(end))
  #|    }
  #|  }
  #|  {
  #|    text: if from == 0 && view.length() == self.text.length() {
  #|      self.text
  #|    } else {
  #|      view.to_owned()
  #|    },
  #|    start: start.unwrap_or(self.start).max(@int.MIN_VALUE + from) - from,
  #|    offset: self.offset + from,
  #|    origin_column: origin,
  #|    indentation_end: indent_end,
  #|    columns: self.columns,
  #|  }
  #|}
  #|
  #|///|
  #|/// Offset of the physical line's first non-whitespace code unit, relative to
  #|/// this segment. A negative value places it before the embedded fragment.
  #|pub fn Line::whitespace_end(self : Line) -> Int32 {
  #|  self.indentation_end - self.offset
  #|}
  #|
  #|///|
  #|/// A view of this fragment backed by the physical line. Its start offset
  #|/// and backing text support lookbehind without allocating a prefix.
  #|pub fn Line::physical_view(self : Line) -> StringView {
  #|  self.columns.text.unsafe_view(
  #|    start=self.offset,
  #|    end=self.offset + self.text.length(),
  #|  )
  #|}
  #|
  #|///|
  #|/// Find a nonempty literal at or after a UTF-16 offset, within this fragment.
  #|/// Embedded readers of one physical line share forward delimiter searches.
  #|/// Set shared=false for a progressive reader restricted to its current segment.
  #|pub fn Line::find_literal(
  #|  self : Line,
  #|  needle : String,
  #|  from : Int32,
  #|  shared~ : Bool = true,
  #|) -> Int32? {
  #|  if shared {
  #|    return self.cached_find(needle, from, false)
  #|  }
  #|  guard !needle.is_empty() && from >= 0 && from <= self.text.length() else {
  #|    return None
  #|  }
  #|  self.text
  #|  .unsafe_view(start=from, end=self.text.length())
  #|  .find(needle[:])
  #|  .map(i => from + i)
  #|}
  #|
  #|///|
  #|// An entry covers candidate starts [first, end). Its last candidate can be
  #|

///|
pub let sample_mscgen : String =
  #|# MscGen sample
  #|msc {
  #|  hscale = "1.5", arcgradient = "8";
  #|  a [label="Client"], b [label="Server", textcolor="red"];
  #|  // line comment
  #|  a => b [label="request()"];
  #|  b >> a [label="response"];
  #|  a -x b [label="lost"];
  #|  --- [label="separator"];
  #|  a note b [label="note text"];
  #|  /* block
  #|     comment */
  #|  ...;
  #|  a abox b [label="action"];
  #|}
  #|

///|
pub let sample_mumps : String =
  #|LABEL ; comment
  #| set x=1,y="str" w !,x
  #| i x>0 d sub^ROU q:x=1
  #| s ^G(1)=$P(x,",",2) @ind
  #| . w $$func(1.5e2)
  #|bad "open

///|
pub let sample_nginx : String =
  #|# comment
  #|user www;
  #|http {
  #|  server {
  #|    listen 80;
  #|    server_name example.com;
  #|    location / {
  #|      root /var/www;
  #|      if ($x ~= "a") { return 301; }
  #|    }
  #|  }
  #|}
  #|@media x { a: 1 }
  #|/* c */ <!-- s -->

///|
pub let sample_nsis : String =
  #|; comment
  #|!define VER "1.0"
  #|Name "App ${VER}"
  #|Section "Main" SEC01
  #|  SetOutPath $INSTDIR
  #|  File /r "*.*"
  #|  ${If} $0 == 1
  #|    MessageBox MB_OK 'hi'
  #|  ${EndIf}
  #|SectionEnd
  #|/* block
  #| comment */
  #|Function .onInit
  #|  StrCpy $0 0x1F
  #|FunctionEnd

///|
pub let sample_ntriples : String =
  #|<http://ex.org/s> <http://ex.org/p> "lit"@en .
  #|_:b1 <http://ex.org/p#frag> "typed"^^<http://ex.org/t> .
  #|<http://ex.org/s> <http://ex.org/p> _:b2 .

///|
pub let sample_octave : String =
  #|% comment
  #|function y = f(x)
  #|  y = x' + [1 2]' * 3.5e2i;
  #|  s = "dq""x"; t = 'sq''y';
  #|  %{
  #|  block
  #|  %}
  #|  if x >= 0x1F && ~isnan(NaN)
  #|    disp(sprintf('%d', x));
  #|  end
  #|endfunction
  #|bad = 'unterminated

///|
pub let sample_oz : String =
  #|% comment
  #|local X Y in
  #|  X = 1.5 Y = ~3
  #|  proc {Foo A}
  #|    {Browse A}
  #|  end
  #|  class Bar
  #|    meth init skip end
  #|  end
  #|  /* block */ "str" 'atom' []
  #|end

///|
pub let sample_pascal : String =
  #|program Hello;
  #|{ brace comment }
  #|(* paren
  #| comment *)
  #|var x: Integer = $FF;
  #|begin
  #|  x := 12.5 + 'str''s';
  #|  // line
  #|  WriteLn("dq", NIL, null);
  #|end.
  #|#notmeta

///|
pub let sample_pegjs : String =
  #|start = additive
  #|// comment
  #|additive = left:multiplicative "+" right:additive { return left + right; }
  #|  / [a-z\]]+ /* block */ 'x'
  #|primary = "(" e:additive ")" { return { v: e }; }

///|
pub let sample_perl : String =
  #|#!/usr/bin/perl
  #|use strict;
  #|use warnings;
  #|my $x = 1_000 + 0x1F + 0b101 + 3.14e-2 + .5;
  #|my @arr = qw(a b c);
  #|my %h = (key => 'val', other => "str $x");
  #|print STDERR "hello\n" if defined $x;
  #|my $re = qr/ab+c/i;
  #|$x =~ s/foo/bar/g;
  #|$x =~ tr/a-z/A-Z/;
  #|$x =~ y{a}{b};
  #|$x =~ m{pattern}x;
  #|my $s = q{single} . qq[double $x] . qx<ls>;
  #|my $t = $x / 2;
  #|if ($x =~ /match/) { print $1; }
  #|my $special = $_ . $0 . $@ . $! . $^W . ${10};
  #|my $text = <<EOT;
  #|heredoc body
  #|EOT
  #|my $t2 = <<'END';
  #|raw
  #|END
  #|sub foo { my ($a, $b) = @_; return $h{key} . $h{ other }; }
  #|local $| = 1;
  #|@{$ref}; %$ref; &foo(1);
  #|Package::Name->new;
  #|foo::bar(1);
  #|`backtick $x`;
  #|my $str = "multi
  #|line";
  #|=item doc
  #|stuff
  #|=cut
  #|__END__
  #|rest is comment

///|
pub let sample_php : String =
  #|<!DOCTYPE html>
  #|<html><body>
  #|<?php
  #|// PHP sample
  #|namespace App\Models;
  #|use Illuminate\Support\Str;
  #|/** Doc block */
  #|#[Attribute]
  #|final class User extends Model implements JsonSerializable {
  #|    private const MAX = 0x1F;
  #|    public function __construct(private readonly string $name = "x") {}
  #|    public function greet(?int $n = null): string {
  #|        $s = "Hello {$this->name} and $n\n";
  #|        $t = 'single \'quoted\'';
  #|        $h = <<<EOT
  #|        Heredoc $s
  #|        EOT;
  #|        return match (true) { $n > 1 => strtoupper($s), default => $t };
  #|    }
  #|}
  #|$arr = ['a' => 1, 'b' => 2.5e3];
  #|foreach ($arr as $k => $v) { echo $k . $v; }
  #|# hash comment
  #|?>
  #|<p><?= htmlspecialchars($name) ?></p>
  #|</body></html>
  #|

///|
pub let sample_pig : String =
  #|-- comment
  #|A = LOAD 'data' USING PigStorage(',') AS (x:int, y:chararray);
  #|/* block */
  #|B = FILTER A BY x > 10 AND y MATCHES "a.*";
  #|C = FOREACH (GROUP B BY x) GENERATE group, COUNT(B), flatten(group);
  #|DUMP C;

///|
pub let sample_powershell : String =
  #|# PowerShell sample
  #|<#
  #|  Block comment
  #|#>
  #|param([string]$Name = "world", [int]$Count = 0x1F)
  #|function Get-Greeting {
  #|  [CmdletBinding()]
  #|  param([Parameter(Mandatory)][string]$Who)
  #|  return "Hello, $Who! $(Get-Date -Format 'yyyy')"
  #|}
  #|$items = @(1, 2.5, 3e2)
  #|$map = @{ Key = 'value'; Other = $true }
  #|foreach ($i in $items) { if ($i -gt 1 -and $i -ne 3) { Write-Host $i } }
  #|Get-ChildItem -Path . -Recurse | Where-Object { $_.Length -gt 1kb } | Select-Object Name
  #|$here = @"
  #|Here-string $Name
  #|"@
  #|try { throw "oops" } catch [System.Exception] { $_.Exception.Message } finally { }
  #|[Math]::Round(3.14159, 2)
  #|

///|
pub let sample_properties : String =
  #|# comment
  #|! bang
  #|; semi
  #|[section] after
  #|key = value
  #|key2: multi \
  #|  continued
  #|  key3=v
  #|
  #|other

///|
pub let sample_protobuf : String =
  #|syntax = "proto3";
  #|// comment
  #|message Foo {
  #|  required int32 id = 1 [default = -0x1F];
  #|  optional string name = 2;
  #|  repeated double v = 3.5e+2;
  #|  bytes b = 'x''y';
  #|}
  #|service S { rpc Get(Foo) returns (Foo); }

///|
pub let sample_pug : String =
  #|doctype html
  #|html(lang="en")
  #|  head
  #|    title= pageTitle
  #|    script(type='text/javascript').
  #|      if (foo) { bar(1 + 5) }
  #|    style.
  #|      body { color: red }
  #|  body
  #|    // a comment
  #|      continued comment
  #|    h1#main.big.red(class=active ? 'on' : 'off', data-x={a: [1, 2]}) Pug - #{name}
  #|    extends layout
  #|    block content
  #|    include:markdown-it article.md
  #|    include foo/bar
  #|    mixin list(items)
  #|    +list(['a', 'b'])
  #|    +#{dyn}(x)
  #|    each item, i in items
  #|      li= item
  #|    case friends
  #|      when 0: p none
  #|      default: p many
  #|    if user.admin
  #|      p Admin
  #|    else
  #|      | plain text #{interp}
  #|    - var x = 1
  #|    != raw
  #|    a(href='/x')&attributes({'data-y': 1})
  #|    <div class="raw">html</div>
  #|    p.
  #|      dotted text
  #|    :markdown
  #|      # heading
  #|    while n < 4
  #|    yield

///|
pub let sample_puppet : String =
  #|# comment
  #|class apache::vhost ($port = 80) {
  #|  include apache
  #|  package { 'httpd':
  #|    ensure => present,
  #|  }
  #|  file { "/etc/${name}.conf":
  #|    content => template('x'),
  #|  }
  #|  @@user { 'bob': }
  #|  if $::osfamily == 'RedHat' { notify { 'x': } }
  #|  Service['httpd'] -> /regex/ 42
  #|}

///|
pub let sample_python : String =
  #|#!/usr/bin/env python3
  #|"""Module docstring
  #|spanning lines."""
  #|from __future__ import annotations
  #|import asyncio, re as regex
  #|from dataclasses import dataclass, field
  #|
  #|@dataclass(frozen=True)
  #|class Point:
  #|    x: float = 0.0
  #|    y: float = field(default=1.5e3)
  #|
  #|    def __add__(self, other: "Point") -> "Point":
  #|        return Point(self.x + other.x, self.y + other.y)
  #|
  #|async def fetch(url: str, *args, timeout: int = 0x1F, **kwargs) -> bytes | None:
  #|    try:
  #|        async with session.get(url) as resp:
  #|            return await resp.read()
  #|    except (TimeoutError, OSError) as e:
  #|        raise RuntimeError(f"failed {url!r}: {e}") from e
  #|    finally:
  #|        pass
  #|
  #|nums = [n ** 2 for n in range(10) if n % 2 == 0 and not n in {3, 5}]
  #|s = 'single' + "double\n" + r"raw \d+" + b"bytes" + f"{nums[0]:>10}"
  #|lam = lambda a, b=2: a @ b
  #|match command.split():
  #|    case ["go", direction]: print(direction)
  #|    case _: ...
  #|n = 1_000_000 + 0o17 + 0b1010 + 3j
  #|# comment
  #|global_var: int = None if True else False
  #|# Generates native.html: the upstream test page, minus the upstream JS files
  #|# for modes that are ported natively to MoonBit, so that the upstream mode
  #|# tests exercise the MoonBit implementations.
  #|import os, re
  #|here = os.path.dirname(os.path.realpath(__file__))
  #|root = os.path.dirname(here)
  #|native = sorted(d for d in os.listdir(os.path.join(root, "modes"))
  #|                if os.path.isdir(os.path.join(root, "modes", d)))
  #|s = open(os.path.join(here, "index.html")).read()
  #|for m in native:
  #|    s = s.replace('<script src="../.repos/codemirror5/mode/%s/%s.js"></script>' % (m, m), "")
  #|# Addons ported natively: the leading comment of an addon/**/*.mbt file
  #|# names the upstream scripts it ports ("port of addon/<dir>/<name>.js").
  #|native_addons = set()
  #|for dirpath, _, files in os.walk(os.path.join(root, "addon")):
  #|    for f in files:
  #|        if f.endswith(".mbt"):
  #|            head = []
  #|            for line in open(os.path.join(dirpath, f)):
  #|                if not line.startswith("//"):
  #|                    break
  #|                head.append(line)
  #|            text = "".join(head)
  #|            if "port" in text.lower():
  #|                for m in re.finditer(r"addon/([\w./-]+?)\.js", text):
  #|                    native_addons.add(m.group(1))
  #|for a in sorted(native_addons):
  #|    s = s.replace('<script src="../.repos/codemirror5/addon/%s.js"></script>' % a, "")
  #|print("native addons:", sorted(native_addons))
  #|# Upstream's legacy rule makes the first defined mode the default; there,
  #|# css.js is the first mode script loaded, so keep that default.
  #|marker = "</script>\n<script src=\"../.repos/codemirror5/mode/meta.js\"></script>"
  #|s = s.replace("<script src=\"../.repos/codemirror5/mode/meta.js\"></script>",
  #|              "<script>CodeMirror.defaults.mode = \"css\"</script>\n<script src=\"../.repos/codemirror5/mode/meta.js\"></script>", 1)
  #|# Keep the heading short: the scroll tests depend on where the editor sits
  #|# in the window.
  #|s = s.replace("<h2>Test Suite</h2>", "<h2 title=\"%s\">Test Suite (%d native modes)</h2>" % (", ".join(native), len(native)))
  #|open(os.path.join(here, "native.html"), "w").write(s)
  #|print("native modes:", native)
  #|

///|
pub let sample_q : String =
  #|/ comment
  #|f:{[x;y] x+y*2}
  #|t:([] a:1 2 3; b:`x`y`z)
  #|select from t where a>1
  #|2020.01.01 12:30:00 0x1F 101b 12i 3.5e2 0N
  #|"str\"ing"
  #|/
  #|block
  #|\
  #|x: 1 / trailing
  #|\l script

///|
pub let sample_r : String =
  #|# comment
  #|x <- c(1, 2.5e3, 0x1F, .5, 10L)
  #|f <- function(a, b = 2) {
  #|  if (a > b) a else b
  #|}
  #|y %in% z; `odd name` -> w
  #|s <- "esc \x41 \u{1F} str"
  #|for (i in 1:10)
  #|  print(i)
  #|list(a = TRUE, b = NA)

///|
pub let sample_rpm : String =
  #|Name: foo
  #|# comment
  #|%description
  #|Text $RPM_BUILD_ROOT ${X}
  #|%if 0%{?fedora} >= 20
  #|%ifarch x86_64
  #|%endif
  #|%attr(0755,root,root) %{_bindir}/foo
  #|%else
  #|noarch

///|
pub let sample_rpm_changes : String =
  #|-------------------------------------------------------------------
  #|Mon Jan  2 12:34:56 UTC 2017 - user@example.com
  #|
  #|- Updated to 1.2

///|
pub let sample_rst : String =
  #|=====
  #|Title
  #|=====
  #|
  #|Some **strong** and *emphasis* and ``literal`` text, 42 +3 -7 http://example.com/path.
  #|
  #|A :role:`text` and `text`:role: and :math:`x^2 + y` here.
  #|
  #|See |subst|_ and [1]_ and [#note]_ and [CIT2002]_ and link_ and `long link`_.
  #|
  #|.. |subst| image:: foo.png
  #|.. _target: http://x.org
  #|.. [1] Footnote text.
  #|.. [CIT2002] Citation.
  #|.. note:: Admonition
  #|   continued
  #|.. math::
  #|
  #|   \alpha + \beta
  #|
  #|.. code-block:: python
  #|
  #|   def foo(x):
  #|       return x
  #|
  #|.. This is a comment
  #|   still comment
  #|
  #|Literal block::
  #|
  #|   verbatim text
  #|
  #|>>> print(1)
  #|
  #|    >>> x = 2
  #|

///|
pub let sample_ruby : String =
  #|# Ruby sample
  #|require 'json'
  #|module Demo
  #|  class Point < Struct.new(:x, :y)
  #|    attr_reader :name
  #|    CONST = 0x1F
  #|    def initialize(name = "p", **opts)
  #|      @name = name
  #|      @@count ||= 0
  #|    end
  #|    def to_s = "Point(#{x}, #{y}) #{@name}"
  #|    def each(&block) = [x, y].each(&block)
  #|  end
  #|end
  #|p = Demo::Point.new(1, 2.5e3)
  #|puts p.to_s if p.respond_to?(:to_s) && !p.nil?
  #|%w[a b c].map(&:upcase).each_with_index { |s, i| puts "#{i}: #{s}" }
  #|re = /ab+c/i =~ "xabbc"
  #|text = <<~HEREDOC
  #|  Heredoc #{p.x}
  #|HEREDOC
  #|sym = :symbol; h = { key: 'v', "k2" => nil }
  #|=begin
  #|block comment
  #|=end
  #|case p.x when 1..3 then :low else :high end
  #|

///|
pub let sample_rust : String =
  #|//! Crate doc
  #|use std::collections::HashMap;
  #|/// Doc comment
  #|#[derive(Debug, Clone, PartialEq)]
  #|pub struct Point<T: Copy> { x: T, y: T }
  #|impl<T: Copy + std::ops::Add<Output = T>> Point<T> {
  #|    pub const fn new(x: T, y: T) -> Self { Self { x, y } }
  #|    fn sum(&self) -> T { self.x + self.y }
  #|}
  #|pub enum Shape { Circle(f64), Rect { w: f64, h: f64 } }
  #|fn main() -> Result<(), Box<dyn std::error::Error>> {
  #|    let mut map: HashMap<&str, i32> = HashMap::new();
  #|    let n = 0x1F_u32 + 0b1010 + 1_000;
  #|    let f = 1.5e3_f64;
  #|    let s = "escaped \"quote\"\n";
  #|    let raw = r#"raw "string""#;
  #|    let c = 'c'; let b = b'x';
  #|    /* block /* nested */ comment */
  #|    for (i, v) in [1, 2, 3].iter().enumerate() { map.insert("k", i as i32 * v); }
  #|    match Shape::Circle(1.0) { Shape::Circle(r) if r > 0.0 => println!("{r}"), _ => {} }
  #|    let lifetime: &'static str = "static";
  #|    unsafe { std::ptr::null::<u8>(); }
  #|    Ok(())
  #|}
  #|

///|
pub let sample_sas : String =
  #|/* block
  #|comment */
  #|* line comment;
  #|data work.out;
  #|  set in.data;
  #|  x = 1.5e3; y = 'str';
  #|  if x gt 0 then put x;
  #|  format d date9.;
  #|run;
  #|proc print data=work.out;
  #|run;
  #|%macro foo(a);
  #|  %let b = &a;
  #|%mend;
  #|libname x 'path';

///|
pub let sample_sass : String =
  #|// Sass (indented) sample
  #|@use "sass:math"
  #|$primary: #3c4fe0
  #|=center($w: 100%)
  #|  display: flex
  #|  width: $w
  #|.card
  #|  +center(50%)
  #|  color: darken($primary, 10%)
  #|  &:hover
  #|    color: rgba(0, 0, 0, .5)
  #|  /* block comment
  #|  font: bold #{math.div(16px, 2)}/1.5 "Helvetica", sans-serif
  #|  @if $primary == blue
  #|    border: 1px solid
  #|  @else
  #|    border: none
  #|

///|
pub let sample_scheme : String =
  #|; comment
  #|#| block
  #| comment |#
  #|(define (square x)
  #|  (* x x))
  #|(let ((a 1.5e3) (b #x1F) (c #t))
  #|  (display "str\"ing" |sym bol|)
  #|  '(quoted list (nested))
  #|  #;(commented out) 'atom
  #|  (lambda (y) (+ y 1)))

///|
pub let sample_shell : String =
  #|#!/bin/sh
  #|# Assemble the GitHub Pages demo in _site/. Needs upstream CodeMirror 5 in
  #|# .repos/codemirror5 for the addon stylesheets.
  #|set -e
  #|out=_site
  #|rm -rf "$out"
  #|mkdir -p "$out/css/theme"
  #|package=bundle
  #|if [ -f editor/moon.mod ]; then package=editor/bundle; fi
  #|artifacts=$(moon build "$package" --target js --release --output-json)
  #|bundle=$(printf '%s\n' "$artifacts" | jq -er 'select(.["$message_type"] == "artifact" and .package == "bobzhang/codemirror/bundle") | .path')
  #|cp site/index.html site/unicode-data-LICENSE.txt "$out/"
  #|cp "$bundle" "$out/codemirror.js"
  #|cp css/codemirror.css "$out/css/"
  #|cp css/theme/*.css "$out/css/theme/"
  #|for f in fold/foldgutter.css hint/show-hint.css dialog/dialog.css \
  #|         search/matchesonscrollbar.css scroll/simplescrollbars.css; do
  #|  mkdir -p "$out/addon/$(dirname "$f")"
  #|  cp ".repos/codemirror5/addon/$f" "$out/addon/$f"
  #|done
  #|touch "$out/.nojekyll"
  #|echo "built $out"
  #|
  #|#!/bin/sh
  #|# Assemble the GitHub Pages demo in _site/. Needs upstream CodeMirror 5 in
  #|# .repos/codemirror5 for the addon stylesheets.
  #|set -e
  #|out=_site
  #|rm -rf "$out"
  #|mkdir -p "$out/css/theme"
  #|package=bundle
  #|if [ -f editor/moon.mod ]; then package=editor/bundle; fi
  #|artifacts=$(moon build "$package" --target js --release --output-json)
  #|bundle=$(printf '%s\n' "$artifacts" | jq -er 'select(.["$message_type"] == "artifact" and .package == "bobzhang/codemirror/bundle") | .path')
  #|cp site/index.html site/unicode-data-LICENSE.txt "$out/"
  #|cp "$bundle" "$out/codemirror.js"
  #|cp css/codemirror.css "$out/css/"
  #|cp css/theme/*.css "$out/css/theme/"
  #|for f in fold/foldgutter.css hint/show-hint.css dialog/dialog.css \
  #|         search/matchesonscrollbar.css scroll/simplescrollbars.css; do
  #|  mkdir -p "$out/addon/$(dirname "$f")"
  #|  cp ".repos/codemirror5/addon/$f" "$out/addon/$f"
  #|done
  #|touch "$out/.nojekyll"
  #|echo "built $out"
  #|
  #|

///|
pub let sample_sieve : String =
  #|# comment
  #|require ["fileinto", "reject"];
  #|if header :contains "subject" "spam" {
  #|  fileinto "Junk";
  #|  stop;
  #|} elsif size :over 100K {
  #|  reject text: # note
  #|line
  #|.
  #|;
  #|}
  #|/* block */

///|
pub let sample_slim : String =
  #|doctype html
  #|html lang="en"
  #|  head
  #|    title = @title
  #|    javascript:
  #|      var x = 1;
  #|  body
  #|    / comment
  #|    /! html comment
  #|    #main.container data-id=42
  #|      h1.title Hello #{@name}!
  #|      - @items.each do |item|
  #|        li = link_to item.name, item_path(item)
  #|      == render 'footer'
  #|      p class="note" Text with | pipe
  #|      | Plain text line
  #|      a href="/x" title='y' Link
  #|      = yield
  #|

///|
pub let sample_smalltalk : String =
  #|Object subclass: #Foo
  #|  instanceVariableNames: 'a b'
  #|"comment"
  #|foo: x
  #|  | t u |
  #|  t := x + 3.
  #|  ^[:y | y * 2] value: $a; yourself.
  #|  #(1 2 #sym #'quoted')

///|
pub let sample_smarty : String =
  #|{* comment *}
  #|<div>{$name|upper} {if $x > 1}yes{/if}
  #|{include file="x.tpl" var='a'}
  #|{$obj.prop} {$arr[0]} {foreach $items as $i}{$i@index}{/foreach}</div>
  #|<p class="x">{$a} { not smarty }</p>
  #|{function name=f}{/function}

///|
pub let sample_solr : String =
  #|title:"foo bar" AND body:baz~2 -excluded +required
  #|price:[10 TO 20] && x || y 1.5 ^3 field:12

///|
pub let sample_soy : String =
  #|{namespace demo.templates}
  #|/** Greets a person. */
  #|{template .hello}
  #|  {@param name: string}
  #|  {@param? count: int}
  #|  // line comment
  #|  <div class="greeting">
  #|    Hello {$name}!
  #|    {if $count > 0}
  #|      You have {$count} new {plural $count}{case 1}message{default}messages{/plural}.
  #|    {elseif not $count}
  #|      Nothing.
  #|    {/if}
  #|    {for $i in range(3)}<span>{$i}</span>{/for}
  #|    {call .footer}{param year: 2024 /}{/call}
  #|    {literal}{not a command}{/literal}
  #|  </div>
  #|{/template}
  #|

///|
pub let sample_sparql : String =
  #|PREFIX ex: <http://example.org/>
  #|# comment
  #|SELECT ?x (COUNT(*) AS ?n)
  #|WHERE {
  #|  ?x a ex:Thing ;
  #|     ex:name "name"@en .
  #|  FILTER(?n > 1)
  #|  OPTIONAL { ?x ex:p $y }
  #|}
  #|ORDER BY ?x LIMIT 10

///|
pub let sample_spreadsheet : String =
  #|=SUM(A1:B2)+$C$3*2.5
  #|='Sheet 1'!A1&"str"
  #|=[x\]y]+IF(A1>0,1,0) 12abc \n

///|
pub let sample_sql : String =
  #|-- SQL sample
  #|/* block
  #|   comment */
  #|CREATE TABLE IF NOT EXISTS users (
  #|  id INTEGER PRIMARY KEY AUTOINCREMENT,
  #|  name VARCHAR(255) NOT NULL DEFAULT 'anon',
  #|  score DECIMAL(10, 2) CHECK (score >= 0),
  #|  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  #|);
  #|INSERT INTO users (name, score) VALUES ('O''Brien', 1.5e2), ("dq", 0x1F);
  #|SELECT u.id, COUNT(*) AS n, MAX(o.total) FROM users u
  #|  LEFT JOIN orders o ON o.user_id = u.id
  #|  WHERE u.name LIKE 'A%' AND u.score BETWEEN 1 AND 10 OR u.id IN (SELECT id FROM vip)
  #|  GROUP BY u.id HAVING n > 1 ORDER BY n DESC LIMIT 10;
  #|UPDATE users SET score = score + 1 WHERE id = @id OR id = :param OR id = $1;
  #|WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM t) SELECT * FROM t;
  #|# hash comment (mysql)
  #|DELETE FROM `quoted table` WHERE [bracketed] IS NULL;
  #|

///|
pub let sample_stex : String =
  #|% LaTeX sample
  #|\documentclass[11pt]{article}
  #|\usepackage{amsmath}
  #|\newcommand{\R}{\mathbb{R}}
  #|\begin{document}
  #|\title{Hello \LaTeX}
  #|\maketitle
  #|\section{Intro}\label{sec:intro}
  #|Some \textbf{bold} and \emph{emphasis}, see~\ref{sec:intro} and \cite{knuth}.
  #|Inline math $x^2 + y_i = \frac{1}{2}$ and display:
  #|\[ \int_0^\infty e^{-x}\,dx = 1 \]
  #|\begin{equation}
  #|  f(x) = \sum_{n=0}^{N} a_n x^n \quad \text{for } x \in \R
  #|\end{equation}
  #|\begin{verbatim}
  #|raw \text{not parsed}
  #|\end{verbatim}
  #|Escaped \% percent and \{ braces \}.
  #|\end{document}
  #|

///|
pub let sample_stylus : String =
  #|// comment
  #|@import 'foo'
  #|/* block
  #|   comment */
  #|$color = #fff
  #|$map = { a: 1, b: 2 }
  #|body
  #|  font 14px/1.5 Helvetica, sans-serif
  #|  color $color !important
  #|  background url(img.png)
  #|  &:hover
  #|    color red
  #|  &__elem
  #|    margin 0 auto
  #|  .item, #main > a
  #|    padding: 10px 2em
  #|    -webkit-border-radius 3px
  #|  a.b
  #|    width calc(100% - 10px)
  #|@media screen and (max-width: 600px)
  #|  div
  #|    display none
  #|@keyframes spin
  #|  0%
  #|    opacity 0
  #|  100%
  #|    opacity 1
  #|mixin(args...)
  #|  if args is defined
  #|    border args
  #|  else
  #|    return null
  #|+block-mix()
  #|  color: blue
  #|.foo
  #|  @extend .bar
  #|  {$prop} 1px
  #|  a = b if c
  #|  i = 0
  #|table
  #|  border-collapse collapse
  #|input[type=text]
  #|  color: rgba(0, 0, 0, .5)
  #|@font-face
  #|  font-family Foo
  #|  src url("foo.woff")

///|
pub let sample_swift : String =
  #|// Swift sample
  #|import Foundation
  #|/// Doc comment
  #|@available(iOS 15, *)
  #|public struct Point<T: Numeric>: Equatable {
  #|  var x: T, y: T
  #|  static let origin = Point(x: 0, y: 0)
  #|  mutating func move(by dx: T) { x += dx }
  #|}
  #|protocol Shape { var area: Double { get } }
  #|enum Result<Success, Failure: Error> { case success(Success), failure(Failure) }
  #|final class Circle: Shape {
  #|  private(set) var r: Double = 1.5e3
  #|  var area: Double { .pi * r * r }
  #|  init?(r: Double) { guard r > 0 else { return nil }; self.r = r }
  #|}
  #|let n = 0x1F + 0b1010 + 0o17 + 1_000
  #|let s = "Hello \(n) world\n"
  #|let multi = """
  #|  multi-line "quoted"
  #|  """
  #|/* block /* nested */ comment */
  #|func run() async throws -> [Int] { try await Task.sleep(nanoseconds: 1); return [1, 2].map { $0 * 2 } }
  #|#if DEBUG
  #|print(s)
  #|#endif
  #|

///|
pub let sample_tcl : String =
  #|# comment
  #|proc foo {a b} {
  #|  set x [expr {$a + 12.5}]
  #|  if ($x > 0) { puts "str $x" }
  #|  #* block
  #|  comment *#
  #|  return $::env(HOME)
  #|}
  #|#[[ unparsed ]] #
  #|"odd

///|
pub let sample_textile : String =
  #|h1. Textile heading
  #|
  #|p(class#id). A paragraph with *strong*, _emphasis_, **bold**, __italic__, -deleted-, +inserted+, ^sup^ and ~sub~.
  #|
  #|bq. A block quote.
  #|
  #|* bullet one
  #|** nested bullet
  #|# numbered
  #|## nested numbered
  #|
  #|"link text":http://example.com and !image.png(alt)!
  #|
  #||_. Header |_. Other |
  #|| cell | @code@ |
  #|
  #|bc. block code
  #|  continued
  #|
  #|notextile. <b>raw</b>
  #|
  #|fn1. Footnote text.[1]
  #|

///|
pub let sample_tiddlywiki : String =
  #|! Header
  #|!! Sub header
  #|* list item
  #|## numbered
  #|; term
  #|: description
  #|> quote
  #||table|cell|
  #|----
  #|/***
  #|***/
  #|<<<
  #|quoted block
  #|<<<
  #|{{{
  #|code block
  #|}}}
  #|//{{{
  #|js
  #|//}}}
  #|<!--{{{-->
  #|<!--}}}-->
  #|Some ''bold'' and //italic// and __underline__ and --strike-- and -- mdash.
  #|A [[link]] and http://example.com/x and file://foo, @space-name, 123 and "q" ~NoCamel.
  #|/% hidden %/ {{{inline code}}} <<tag foo>> <<newTiddler label:x>>
  #|<<macro

///|
pub let sample_tiki : String =
  #|!!! Header
  #|* list item
  #|# numbered
  #|+ item
  #|Some __bold__ and ''italic'' and ((WikiLink)) and [http://x.org|label].
  #|||table|row||
  #|-=title bar=- and --deleted-- and ===underline=== and ::centered:: and ^box^
  #|~np~no parse~/np~
  #|{PLUGIN(name="value" other='x' bare=word, foo=>bar)}content{PLUGIN}
  #|{img src=foo.png}
  #|{/div}
  #|::multi
  #|line::

///|
pub let sample_toml : String =
  #|# comment
  #|title = "TOML \"x\""
  #|[owner]
  #|name = 'Tom'
  #|dob = 1979-05-27T07:32:00Z
  #|[[arr]]
  #|ports = [ 8001, 8002 ]
  #|enabled = true
  #|f = -3.14
  #|"quoted key" = 1

///|
pub let sample_tornado : String =
  #|<html>
  #|{% if x %}<b>{{ name }}</b>{% end %}
  #|{# comment #}
  #|<p class="a">{{ escape(y) }}</p>

///|
pub let sample_troff : String =
  #|.TH TITLE 1
  #|.SH NAME
  #|.B bold
  #|\fBbold\fR \m[red]x\s+2y \(em \*(Tm
  #|.\" comment
  #|.PP
  #|.br
  #|text-word here

///|
pub let sample_ttcn_cfg : String =
  #|# comment
  #|[LOGGING]
  #|LogFile := "log.txt"
  #|FileMask := TTCN_ERROR | TTCN_USER
  #|[EXECUTE]
  #|Foo.tc 12 '01'B

///|
pub let sample_ttcn : String =
  #|// comment
  #|module Foo {
  #|  type record R { integer x, charstring s }
  #|  /* block */
  #|  testcase tc() runs on C system S {
  #|    var integer i := 5;
  #|    timer t; t.start(1.5);
  #|    p.send('0101'B);
  #|    setverdict(pass);
  #|    @try { } @catch(e) { }
  #|  }
  #|  #define X %macro
  #|}

///|
pub let sample_turtle : String =
  #|@prefix ex: <http://example.org/> .
  #|# comment
  #|ex:Book a ex:Thing ;
  #|  ex:title "Title"@en ;
  #|  ex:tags ( "a" 'b' ) ;
  #|  ex:obj [ ex:p Upper ] .

///|
pub let sample_twig : String =
  #|{% block content %}
  #|  {{ user.name|upper ~ "!" }}
  #|  {# comment #}
  #|  {% for i in 1..10 %}{{ i is even }}{% endfor %}
  #|{%- if a == true -%}x{% endif %}
  #|<div>{{ x }}</div>
  #|{% if y %}<b>z</b>{% endif %}

///|
pub let sample_vb : String =
  #|' comment
  #|Module Main
  #|  Sub Main()
  #|    Dim x As Integer = &H1F + 1.5F + 10L
  #|    If x > 0 Then
  #|      Console.WriteLine("Hello ""q""")
  #|    Else
  #|    End If
  #|    Do
  #|    Loop
  #|  End Sub
  #|End Module

///|
pub let sample_vbscript : String =
  #|' comment
  #|Option Explicit
  #|Dim x, y
  #|x = &H1F + 1.5 + 10L
  #|If x > 0 Then
  #|  MsgBox "Hello ""q""", vbOKOnly
  #|Else
  #|  WScript.Echo err.Number
  #|End If
  #|Function F(a)
  #|  F = Len(a) Mod 2
  #|End Function
  #|rem another comment
  #|Do While x
  #|Loop

///|
pub let sample_velocity : String =
  #|## comment
  #|#* block *#
  #|#set($x = "str $name")
  #|#if($x == 1)
  #|  $foreach.count $obj.method('a', 2)
  #|#elseif(!$y)
  #|  #[[ unparsed ]]#
  #|#end
  #|#@macro($a) text #{end}

///|
pub let sample_verilog : String =
  #|module foo #(parameter W = 8) (input wire [W-1:0] a, output reg b);
  #|  `define X 1
  #|  `ifdef X
  #|  always @(posedge clk) begin
  #|    b <= 8'hFF + 4'b1010 + 3.5e2;
  #|    $display("%d", a);
  #|  end
  #|  `endif
  #|  `uvm_object_utils_begin(foo)
  #|  `uvm_object_utils_end
  #|endmodule

///|
pub let sample_tlv : String =
  #|\m4_TLV_version 1d: tl-x.org
  #|\SV
  #|   module top(input clk);
  #|\TLV
  #|   |calc
  #|      @1
  #|         $reset = *reset;
  #|         // comment
  #|         $val[7:0] = >>1$val + 1;
  #|         /* block
  #|         */ m4+foo(x)
  #|      ?$valid
  #|	$bad
  #|\SV
  #|   endmodule

///|
pub let sample_vhdl : String =
  #|-- comment
  #|library IEEE;
  #|use IEEE.std_logic_1164.all;
  #|entity foo is
  #|  port (a : in std_logic; b : out bit);
  #|end foo;
  #|architecture rtl of foo is
  #|begin
  #|  b <= '1' when a = "0101" else '0';
  #|  `meta $x
  #|end rtl;

///|
pub let sample_vue : String =
  #|<template>
  #|  <div id="app" :class="{ active: isActive }" @click="go">
  #|    {{ message | upper }} and {{ other }}
  #|    <p v-if="seen">Now</p>
  #|  </div>
  #|</template>
  #|<template lang="pug">
  #|div#app
  #|  p= msg
  #|</template>
  #|<script>
  #|export default {
  #|  data() { return { message: 'Hi' } }
  #|}
  #|</script>
  #|<script lang="coffee">
  #|x = (a) -> a * 2
  #|</script>
  #|<style lang="stylus">
  #|.app
  #|  color red
  #|</style>
  #|<style lang="scss" scoped>
  #|$c: #fff;
  #|.a { .b { color: $c; } }
  #|</style>
  #|<style>
  #|body { margin: 0 }
  #|</style>

///|
pub let sample_wast : String =
  #|;; WebAssembly text sample
  #|(module
  #|  (type $t0 (func (param i32 i32) (result i32)))
  #|  (import "env" "log" (func $log (param i32)))
  #|  (memory $mem 1)
  #|  (data (i32.const 0) "hello\00\n")
  #|  (global $g (mut i32) (i32.const 0x1F))
  #|  (func $add (export "add") (type $t0) (param $a i32) (param $b i32) (result i32)
  #|    local.get $a
  #|    local.get $b
  #|    i32.add)
  #|  (; block
  #|     comment ;)
  #|  (func $f (result f64)
  #|    (f64.mul (f64.const 1.5e3) (f64.const -0x1p-2)))
  #|  (table 2 funcref)
  #|  (start $f))
  #|

///|
pub let sample_webidl : String =
  #|// comment
  #|[Constructor, Exposed=Window]
  #|interface Foo : Bar {
  #|  attribute unsigned long x;
  #|  readonly attribute DOMString? name;
  #|  void f(optional boolean b = true, any... rest);
  #|  const double PI = 3.14e0;
  #|  /* multi
  #|  line */
  #|};
  #|typedef sequence<long> Longs;
  #|Foo implements Baz;

///|
pub let sample_xml : String =
  #|<?xml version="1.0" encoding="UTF-8"?>
  #|<!DOCTYPE note SYSTEM "note.dtd">
  #|<!-- XML sample
  #|     with a multi-line comment -->
  #|<catalog xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version='2'>
  #|  <book id="bk101" available="true">
  #|    <title lang="en">XML &amp; Friends</title>
  #|    <price currency="USD">44.95</price>
  #|    <description><![CDATA[Raw <b>markup</b> & stuff]]></description>
  #|    <empty/>
  #|  </book>
  #|  <?processing instruction?>
  #|  <unclosed attr="x"
  #|</catalog>
  #|

///|
pub let sample_xquery : String =
  #|xquery version "3.1";
  #|(: XQuery sample (: nested :) comment :)
  #|declare namespace ex = "http://example.com/ns";
  #|declare variable $limit as xs:integer := 10;
  #|declare function local:greet($name as xs:string) as xs:string {
  #|  concat("Hello, ", $name, "!")
  #|};
  #|for $b in doc("books.xml")//book[@available = 'true']
  #|let $p := xs:decimal($b/price)
  #|where $p > 1.5e1 and not(empty($b/title))
  #|order by $p descending
  #|return
  #|  <result id="{ $b/@id }">{ local:greet(string($b/title)) }</result>,
  #|map { "a": 1, "b": [1, 2, 3] }
  #|

///|
pub let sample_yacas : String =
  #|// comment
  #|/* block */
  #|f(x) := x^2 + 1.5e3;
  #|Integrate(x) Sin(x);
  #|While(i < 10) [ i++; ];
  #|10 # g(_n) <-- n!;
  #|"str\"ing"

///|
pub let sample_yaml_frontmatter : String =
  #|---
  #|title: Hello
  #|tags: [a, b]
  #|---
  #|# Heading
  #|
  #|Some *text* and `code`.

///|
pub let sample_yaml : String =
  #|---
  #|# comment
  #|key: value
  #|list:
  #|  - item 1
  #|  - &anchor item
  #|num: 12.5
  #|bool: yes
  #|obj: {a: 1, b: [x, y], c: 'q'}
  #|lit: |
  #|  block text
  #|  more
  #|next: "dq" # c
  #|...

///|
pub let sample_z80 : String =
  #|start:  ld a, (hl)
  #|        jp nz, loop ; comment
  #|        ld b, 0FFh
  #|        .org 100h
  #|#define X
  #|        db "str\"", 'a', $1F, %0101
  #|        ld ixh, 1

///|
pub let sample_ez80 : String =
  #|        ld.sil a, (ix+1)
  #|        call.lil func
  #|        lea ix, iy+2
