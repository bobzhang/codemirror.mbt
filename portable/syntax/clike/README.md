# C-family languages

One lexer for the C family, configured per dialect when the mode is built:
`mode(dialect)` returns a `Mode[State]`, and each dialect has a ready
`Tokenizer`.

| Dialect | Tokenizer | Names in `languages` |
| --- | --- | --- |
| `C` | `c` | `clike`, `c`, `h` |
| `Cpp` | `cpp` | `cpp`, `c++`, `cc`, `cxx`, `hpp` |
| `Java` | `java` | `java` |
| `CSharp` | `csharp` | `csharp`, `c#`, `cs` |
| `Kotlin` | `kotlin` | `kotlin`, `kt` |
| `Scala` | `scala` | `scala` |
| `ObjectiveC` | `objective_c` | `objective-c`, `objc` |
| `ObjectiveCpp` | `objective_cpp` | `objective-c++`, `objcpp` |
| `Dart` | `dart` | `dart` |
| `Glsl` | `glsl` | `glsl` |
| `NesC` | `nesc` | `nesc` |
| `Squirrel` | `squirrel` | `squirrel` |
| `Ceylon` | `ceylon` | `ceylon` |

## State

The state between lines is what a line leaves open, and nothing else:

- `Code`.
- `Comment(depth, doc)`: a block comment, with its nesting depth in Kotlin,
  Scala and Dart, whose comments nest.
- `Text(quote)`: a string that continues on the next line. The quote is
  fixed by the string's opening: how it closes (`"""`, `)delim"` for a C++
  raw string), how it escapes (`\`, doubled `""`, or not at all) and how it
  interpolates (`$x` and `${}`, C#'s `{}`, Ceylon's ``` `` ```). Java text
  blocks, C# verbatim and raw strings, Kotlin, Scala and Dart triple-quoted
  strings, Squirrel verbatim strings, every Ceylon string, and a C string
  whose line ends in `\` continue.

A line that ends inside an interpolation resumes the string around it on the
next line; the code inside the interpolation does not carry over, nor does a
block comment left open there.

## Within a line

The mode colors what the line itself shows:

- **Declarations.** The name after a defining keyword is declared: `class`,
  `struct`, `interface`, `enum`, `record`, `trait`, `object`, `typealias`
  declare a type; `fun`, `def`, `function` a function; `val`, `var`,
  `local`, `value` a variable. In the type-first dialects (C, C++, Java, C#,
  Objective-C, Dart, GLSL, nesC, Ceylon) a name after a type or after
  another name is declared: `int main(` declares a function, `String name`
  a variable, and in C# `string Name {` a property. `public Name(` and
  `explicit Name(` declare constructors. `#define NAME(` declares a macro.
- **Types.** Built-in types are `type+builtin`. `PascalCase` names are types
  in every dialect but C, GLSL, nesC and Squirrel, every capitalized name is
  a type in Ceylon, and `size_t`-style names are types in the C dialects.
  `<...>` after a name is a type argument list when its contents can only be
  types (`List<Circle>`, `std::vector<int>`, but not `i < n;`): its angle
  brackets are punctuation and its names are types. `*` and `&` after a type
  stay part of it in the C dialects (`char **argv` declares `argv`), and so
  does `?` in C#, Kotlin and Dart (`int? x`).
- **Calls and members.** `name(` is a call. `Name(` builds a type in Java,
  Kotlin, Scala, Dart and Ceylon, and after `new` everywhere. In Kotlin and
  Scala `name {` is a call with a trailing lambda. A name after `.`, `?.` or
  (in the C dialects) `->` is a property or a method.
- **Meta.** Preprocessor directives, `::` namespace qualifiers (`std::`),
  the path after `package`, `import`, `using` and `namespace`, annotations
  (`@Override`) and C# attributes (`[Serializable]`) are meta. An
  `#include <path>` is a string.
- **Literals.** `true`, `false` and `null` are keywords; `NULL`, `YES`-style
  macros and GLSL's `gl_*` names are built-in variables. Escapes inside
  strings and characters are `escape`, and so are interpolation delimiters.
  `ALL_CAPS` names are `readonly`. `this` and `self` (and Objective-C's
  `super`) are `variable+builtin`.
- **Objective-C.** `@interface` and the other `@` keywords are keywords,
  `@"..."` is a string and `@42` a number. In a method declaration
  (`- (void)name:(T)x`) the selector parts are function declarations and
  the parameters variable declarations; inside `[receiver selector:arg]`
  the selector parts are calls.

## Comparison with the CodeMirror modes

`../../golden/compare_systems_test.mbt` compares every dialect with its
golden sample. Every difference below is intended. Differences that every
dialect shares:

- **gap → punctuation**: brackets, `,`, `;`, `:`, `.` and `::` are typed.
- **type → type+builtin**: `int`, `double`, `String` and the other types
  the language provides are built in.
- **variable → variable+declaration**, **→ function+declaration**,
  **→ type+declaration**: declarations, as above. CodeMirror's `def` covered
  only some of them and colored type names as variables.
- **variable → function**: calls.
- **variable → property**: members after `.`.
- **variable → meta**: package paths and qualifiers.
- **operator → punctuation**: the angle brackets of type arguments.
- **string → escape**: escapes and interpolation delimiters.
- **comment → comment+doc**: `/** */`, `///` and `//!` doc comments.

### C (238 of 412 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 42 | Punctuation is typed |
| type → type+builtin | 41 | `int`, `char`, `unsigned` are built in |
| variable → variable+declaration | 28 | `int x;`, parameters and locals are declared |
| meta → punctuation, variable, operator | 22 | A `#define` body is code; only the directive is meta |
| string → escape | 10 | Escapes in strings and characters |
| meta → string | 9 | `#include <stdio.h>`: the path is a string |
| variable → function | 6 | `printf(` is a call |
| variable+declaration → type+declaration | 5 | `struct point` declares a type |
| type → operator | 4 | The `*` of a pointer is an operator; the type stays the type |
| variable+declaration → function+declaration | 4 | `int main(` declares a function |
| meta → function+declaration | 3 | `#define MAX(` declares a macro |

### C++ (301 of 474 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 57 | Punctuation is typed |
| variable → variable+declaration | 24 | Declarations after a type, `auto` included |
| variable → type | 17 | `Base`, `T` and template parameters are types |
| type → type+builtin | 12 | Built-in types |
| variable → keyword | 9 | `co_return` and the other C++20 keywords |
| meta → string | 8 | The `#include` path |
| variable → function | 7 | `std::move(`, `~Box(` |
| variable → meta, type → meta | 9 | `std::` is a namespace qualifier |
| operator → punctuation | 6 | Template angle brackets |
| variable → function+declaration | 6 | `explicit Box(` and `auto get(` |
| variable → punctuation, type → punctuation | 6 | `::` is punctuation |
| variable+declaration → meta | 4 | `namespace demo` names a namespace |
| variable+declaration → function+declaration | 4 | `int main(` |
| variable+declaration → type+declaration | 3 | `class Box` declares a type |
| variable → operator | 1 | The `~` of a destructor |

`std::size_t N` inside `template <...>` is a type: names inside type
arguments are types, and a template value parameter cannot be told apart.

### Java (286 of 662 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 78 | Punctuation is typed |
| variable → type | 77 | `PascalCase` names are types |
| type → type+builtin | 57 | `double`, `String` and the `java.lang` types are built in |
| comment → comment+doc | 28 | Javadoc |
| variable → function+declaration | 27 | Methods and the `public Circle(` constructor |
| variable → meta | 22 | `package` and `import` paths |
| variable → function | 20 | Calls |
| variable → variable+declaration | 16 | Fields, parameters and locals |
| variable → property | 11 | Members after `.` |
| variable+declaration → type+declaration | 11 | `class` and `interface` declare types |
| string → escape | 6 | `'\u0041'` |
| variable → variable+declaration+readonly | 6 | `SERIAL` is declared, and `ALL_CAPS` |
| operator → punctuation | 4 | Type argument brackets |
| keyword → variable+builtin | 4 | `this` |
| variable+builtin+readonly → keyword | 4 | `null` is a keyword |
| type → keyword | 3 | `var` is a keyword that stands for a type |
| variable → property+readonly | 2 | `Math.PI` |

### C# (217 of 474 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → meta | 66 | `using` and `namespace` paths, `[Serializable]`, `#region Helpers` |
| gap → punctuation | 38 | Punctuation is typed |
| comment → comment+doc | 32 | `///` doc comments |
| type → type+builtin | 29 | Built-in types, `Task` included |
| variable → type | 23 | `PascalCase` names and type arguments |
| variable → function | 10 | `Task.FromResult(` |
| string → escape | 8 | `{` `}` of interpolations and `""` in verbatim strings |
| variable → function+declaration | 8 | `RunAsync(` |
| variable → variable+declaration | 6 | Fields and parameters |
| variable+declaration → type+declaration | 6 | `class Person` |
| string → type, variable, operator, number | 8 | Code inside `$"{...}"` is code |
| variable → property | 4 | `p.Name` |
| operator → punctuation | 4 | Type argument brackets |
| variable+declaration → meta | 4 | `namespace Demo` |
| variable → property+declaration | 4 | `string Name { get; init; }` declares a property |
| variable+builtin+readonly → keyword | 4 | `null` |
| variable → keyword | 2 | `or` in a pattern |
| variable → string | 1 | The `$` of `$"..."` belongs to the string |

`{Name}` inside the interpolation is a type: a bare `PascalCase` name is a
type in C#, though C# properties are `PascalCase` too. The `:D2` format of
an interpolation is a string; a `:` inside brackets there (`{(ok ? a : b)}`,
`{f(a: 1)}`) or in `::` is code.

### Kotlin (297 of 508 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 54 | Punctuation is typed |
| variable → function | 36 | Calls, and `map {` with a trailing lambda |
| type → type+builtin | 31 | Kotlin's built-in types |
| variable → meta | 14 | `package` and `import` paths |
| variable+declaration → type+declaration | 14 | `class`, `interface` and `object` declare types |
| string → function, variable, punctuation, operator, readonly | 24 | Code inside `${...}` and `$name` is code |
| operator → punctuation | 6 | Type argument brackets |
| string → escape | 5 | `${`, `}` and `$` |
| variable → type, type+builtin | 10 | Generic parameters `T`, `Array` |
| variable → property | 4 | `args.size` |
| variable+declaration → function+declaration | 4 | `fun main(` |
| variable → function+declaration | 3 | `fun <T> max(`: the name after type parameters |
| variable+declaration → variable+declaration+readonly | 3 | `const val MAX` |
| gap, number → operator | 2 | `..` of `1..3` is one operator |
| variable → operator | 1 | The `*` of `import kotlin.math.*` |

### Scala (250 of 410 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 33 | Punctuation is typed |
| variable → meta | 22 | `import` paths |
| type → type+builtin | 19 | Scala's built-in types |
| variable → type | 16 | `PascalCase` names |
| comment → comment+doc | 15 | Scaladoc |
| variable+declaration → type+declaration | 15 | `trait`, `class` and `object` declare types |
| variable → function | 9 | Calls |
| string → escape, property, variable, punctuation | 13 | Code inside `${...}` and `$name` is code |
| variable+declaration → meta | 4 | `package demo` |
| variable+builtin+readonly → string | 4 | A symbol `'sym` is a string |
| variable+declaration → function+declaration | 4 | `def area` |
| type → property, variable → property | 5 | `Ordering.Int` and `math.Pi` are members |
| variable → string | 1 | The `s` interpolator belongs to its string |

### Objective-C (173 of 485 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 64 | Punctuation is typed |
| variable → type | 60 | `NSString`, `NSObject` and other `PascalCase` classes |
| type → type+builtin | 44 | `int`, `void`, `instancetype`, `id` |
| variable → function+declaration | 40 | Selectors of method declarations |
| meta → string | 25 | The `#import` path |
| variable → variable+declaration | 20 | Properties, parameters, locals |
| keyword → variable+builtin | 13 | `self` and `super` |
| variable+declaration → type+declaration | 12 | `@interface Person` |
| variable → function+builtin | 5 | `NSLog` |
| variable → number, string, punctuation | 11 | `@42` and `@"..."` include their `@`; `@[` is punctuation |
| keyword → function, variable → function | 8 | `[name copy]`, `[super init]`: message selectors are calls |
| variable+declaration → function+declaration | 4 | `int main(` |
| variable → keyword | 3 | `YES` |
| operator → punctuation | 2 | The protocol list `<NSCopying>` |
| variable → operator | 1 | The `^` of a block |

### Objective-C++ (474 of 959 units agree)

The sample is the Objective-C sample followed by the C++ sample, and the
differences are the sums of those two tables: gap → punctuation (121),
variable → type (77), type → type+builtin (56), variable →
function+declaration (46), variable → variable+declaration (44), meta →
string (33), variable+declaration → type+declaration (15), keyword →
variable+builtin (13), variable → keyword (12, `YES` and `co_return`),
variable → function (11), and the smaller groups above.

### Dart (125 of 169 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 14 | Punctuation is typed |
| variable → type | 6 | `Bar` and `Foo()` are types |
| type+builtin → keyword | 6 | `var` is a keyword that stands for a type |
| gap → escape | 5 | `$`, `${` and `}` of interpolations |
| variable → function | 5 | `print(` |
| variable → variable+declaration | 4 | Fields |
| variable → type+declaration | 3 | `class Foo` |
| variable → function+declaration | 1 | `void f()` |

### GLSL (252 of 412 units agree; the sample is the C sample)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 42 | Punctuation is typed |
| variable → keyword | 17 | `switch`, `case` and `default` are GLSL keywords |
| type → type+builtin | 17 | Built-in types |
| meta → punctuation, variable, operator | 22 | A `#define` body is code |
| variable → function | 12 | Calls; `sizeof` is not GLSL |
| variable → variable+declaration | 11 | Declarations after a type |
| string → escape | 10 | Escapes |
| meta → string | 9 | The `#include` path |
| variable → type+declaration | 5 | `struct point` |
| variable → type | 4 | `long` before a name is a type |
| variable → variable+readonly | 4 | `NULL` is `ALL_CAPS` |
| variable → function+declaration, meta → function+declaration | 7 | `int main(`, `#define MAX(` |

### nesC (238 of 412 units agree; the sample is the C sample)

The differences are those of C, except where CodeMirror's nesC dialect
had less: it declared nothing, so `struct point` and `int main(` were
variables (variable → type+declaration, 5; variable → function+declaration,
4); its atoms lacked `NULL` (variable → variable+builtin+readonly, 4); and
it had no pointer rule, so `*` agrees as an operator.

### Squirrel (221 of 412 units agree; the sample is the C sample)

| Old → new | Units | Why |
| --- | ---: | --- |
| type → variable | 55 | Squirrel has no static types; C's type names are plain names |
| meta → comment | 49 | `#` starts a line comment in Squirrel |
| gap → punctuation | 42 | Punctuation is typed |
| variable → keyword | 15 | `for`, `if`, `switch`, `case` |
| variable → function | 12 | Calls |
| string → escape | 10 | Escapes |
| variable → variable+readonly | 4 | `NULL` is `ALL_CAPS` |
| variable+declaration → function | 4 | `int main(` is a call: Squirrel declares with `function` |

### Ceylon (337 of 662 units agree; the sample is the Java sample)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 78 | Punctuation is typed |
| variable → function | 30 | Calls |
| comment → comment+doc | 28 | Doc comments |
| type+builtin → keyword | 28 | `final`, `throws`, `default`: Ceylon's annotations are modifiers |
| variable → variable+declaration | 28 | Declarations after a type |
| variable → meta | 22 | `package` and `import` paths |
| variable → function+declaration | 21 | Methods |
| variable → type | 19 | `implements` before `Shape` and Java's `double`, `int` |
| type → type+declaration, function+declaration, variable+declaration | 28 | `interface Shape`, `public Circle(`, `SERIAL`, and `Shape` after `implements` |
| variable → property | 8 | Members after `.` |
| variable → escape, number | 12 | `'\u0041'`, `1.5e2` |
| operator → punctuation | 4 | Type argument brackets |
| keyword → variable+builtin | 4 | `this` |
| variable+builtin+readonly → keyword | 4 | `null` |
| keyword → property, function | 5 | `System.out`, `List.of(`: a member is never a keyword |
| gap → number | 2 | `.5` |
| variable → property+readonly | 2 | `Math.PI` |
| variable+builtin+readonly → string | 2 | The quotes of `'\u0041'` |

## Indentation

Every dialect indents by rules (`rules.mbt`, `@syntax.IndentRules`), close
to the common formatters (clang-format, Google Java style, dotnet, ktfmt,
dart format, scalafmt): a line's indentation is worked out when it is
asked for, from the lines above it, and highlighting does no indentation
work. The rules read tokens, so brackets and keywords in strings and
comments never count.

- **Brackets:** a line after one that leaves a bracket open goes one unit
  in from it; arguments are indented, not aligned. A line starting with
  `}`, `)` or `]` goes back to the line holding the outermost one's opener,
  and so does the line after one that closes brackets opened above it.
- **`switch`:** `case` and `default` labels go one unit inside the
  `switch`, and the lines after a label one more (Java's `case 0 ->` and
  Scala's `case x =>` too). Java's `default void m()` is not a label.
- **Brace-less bodies:** the line after `if (…)`, `for (…)`, `foreach (…)`,
  `while (…)`, `else` or `do` goes one unit in, and the line after that
  back where the header's statement started; a `{` starting a line after
  such a header stays at the header's level (Allman braces). A `do` loop's
  `} while (…)` is not a header.
- **Continued statements:** a line ending with an operator (a ternary's
  `a ?` and `b :`, Kotlin's `1 ->`, Scala's and Dart's `=` and `=>`
  included) indents the statement's
  later lines one unit; so does a line starting with `.`, Dart's `..`, `?`
  (Kotlin's `?.` and `?:`), `:` (not `::`) or a binary operator (`+`, `-`,
  `*`, `&` and `^` only with a space after them, so not `-1`, `*p`,
  Objective-C's `^(…)` blocks or its `- (void)run` methods), and C#'s query
  clauses (`select`, `orderby`, …). Not continuing: a line ending with `*`
  or `&` after a type, `const` or `auto` (`char *`), a `.*` import,
  Kotlin's nullable `String?`, type arguments' `>`, a label's `:`.
- **Continued headers:** a line starting with `extends`, `implements`,
  `throws`, `permits`, `where`, `with`, `satisfies`, `of`, `requires`, or a
  constructor's initializers' `:`, goes one unit in, and the block it opens
  belongs to the declaration: its body one unit in from the declaration's
  first line, its `}` back there.
- **Left alone (`Pass`):** a line inside a block comment or a string
  spanning lines (text blocks, raw and verbatim strings, a C string
  continued with `\`), except that a comment's line starting with `*`
  lines up under the comment's first line. On Enter, such a line takes the
  previous line's indentation.
- **Preprocessor directives** (C, C++, Objective-C, C#, GLSL, nesC) go to
  column 0, as clang-format writes them, and the lines below look past
  them; so do `goto` labels alone on a line (`end:`). A macro continued with
  `\` keeps its lines as they are. C#'s `#region` and `#endregion` go with
  the code.
- **C++:** access labels (`public:`) sit at their class's level and the
  members one unit in; a `namespace` or `extern "C"` block is not indented.
- **Kotlin** `when` branches and **Ceylon** `case` blocks are ordinary
  lines: Ceylon's `case` lines up with its `switch`.
- **Electric input:** typing `{`, `}`, `]`, `)`, `default:`, `default ->`,
  `public:`, `protected:`, `private:` or a whole `case …:` (`case … ->`,
  `case … =>`) label re-indents the line, and so does typing `.`, `..`,
  `...`, `?` or `:` at its start.

Rules are a good guess, not a parse. On the golden samples they agree with
CodeMirror 5's clike.js (and dart.js) on 525 of 560 answers
(`golden/__snapshot__/indent-rules-<name>.txt`):

| Language | Agree |
| --- | --- |
| C (`clike`) | 36 of 38 |
| C++ | 31 of 38 |
| C# | 33 of 42 |
| Java | 46 of 46 |
| Kotlin | 40 of 40 |
| Scala | 42 of 42 |
| Dart | 24 of 24 |
| GLSL | 36 of 38 |
| nesC | 36 of 38 |
| Objective-C | 44 of 46 |
| Objective-C++ | 75 of 84 |
| Squirrel | 36 of 38 |
| Ceylon | 46 of 46 |

`indent_test.mbt` asks the rules about harder samples recorded from
upstream and lists every difference with its reason; several samples are
indented by 4 columns or oddly on purpose, and rules follow the lines
above as written where upstream counts its contexts. The differences that
remain on conventionally indented code:

| Case | CodeMirror 5 | Rules |
| --- | --- | --- |
| Arguments after `foo(a,`, entries after `{ 1,` | Line up one column past the bracket | One unit in from the line |
| A top-level line after one ending in a type (`static int`, `char *`, `@interface X`, C#'s `[Serializable]`) | Left alone, as it may continue a declaration | Indented as a statement |
| An empty line after a statement that may not have ended (`return total`, an unterminated string) | One unit in | At the statement's level, unless the line ends with an operator |
| An empty line after `switch (…) {` | Where a label's body goes | Where a label goes |
| A C++ `namespace` block | Indented | Not indented, as clang-format writes it |
| C++'s `public:` and `private:` | At the members' level | At the class's level |
| The lines after C#'s `#region …` | One unit in, as if it were an unfinished statement | At the region's level |
| A `goto` label alone on a line | At the statement's level | At column 0 |
| A line continuing a macro after `\` | Left alone (`Pass`) | Kept as it is (`Keep`) |
| `implements …`, `throws …`, `satisfies …` on their own line | Left alone, or two units in | One unit in, the block back at the declaration's level |
| Scala's `def f =` and `case x =>` with the body on the next line | At the definition's level | One unit in, as scalafmt writes it |
| Dart: an interpolation in a single-quoted string that continues on the next line, `'a ${b +` | Keeps the string open | The lexer ends the string at the line end, so the interpolation's `}` closes the enclosing block |

Beyond what a few lines can tell, rules guess, and these come out wrong:

- **Scala 3's significant indentation** (`def run(): Unit =` followed by
  several statements, `object A:`): only the first line after the header
  goes in. Re-indenting such code can change its meaning.
- A brace-less `if (a &&` whose condition closes on a later line: the body
  stays at the header's level (as in JavaScript).
- Nested brace-less `if`s with an `else`: the `else` goes to the outer
  `if`'s level.
- `implements A,` continued with `B {` on the next line, and C++
  initializer lists over several lines: the later lines lose the header's
  indentation.
- A C++ `namespace` whose `{` is on its own line is indented.
- Kotlin's `do { … }` with `while (…)` on a line of its own reads the
  `while` as a loop header.

`rules_test.mbt` re-indents flattened C, C++, Java, C#, Kotlin, Dart and
Scala and checks that re-indenting again changes nothing.

## Not covered

- C# raw strings with more than three quotes, and `$$"""` interpolation.
- A C line comment continued with `\`.
- Kotlin and Scala string templates that span lines lose the template's
  code at the line break; the string continues.
- Objective-C selectors are recognized only inside `[...]` and method
  declarations.
