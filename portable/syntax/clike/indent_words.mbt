// CodeMirror 5's word lists for each C-like dialect, as `indent.mbt` reads
// them: copied from upstream's clike.js and dart.js (pinned in
// .repos/codemirror5). The lexer's own lists differ; indentation follows
// upstream's, because a word's style decides whether it opens a statement
// and whether a declaration continues on the next line.

///|
/// How CodeMirror styles a word, and so what the indenter makes of it.
priv struct Words {
  keywords : @syntax.WordSet
  types : (StringView) -> Bool
  builtin : @syntax.WordSet
  /// C's reserved names, `__x` and `_X`, are built in.
  reserved : Bool
  atoms : @syntax.WordSet
  /// Keywords that start a statement inside a statement (`else`, `if`).
  blocks : @syntax.WordSet
  /// Keywords whose next name is a definition (`struct`, `class`).
  defs : @syntax.WordSet
}

///|
fn word_set(list : String) -> @syntax.WordSet {
  let words : Array[String] = []
  for w in list.split(" ") {
    if w != "" {
      words.push(w.to_owned())
    }
  }
  @syntax.WordSet::new(ReadOnlyArray::from_array(words[:]))
}

///|
let cm_c_keywords : String = "auto if break case register continue return default do sizeof static else struct switch extern typedef union for goto while enum const volatile inline restrict asm fortran"

///|
let cm_cpp_keywords : String = "alignas alignof and and_eq audit axiom bitand bitor catch class compl concept constexpr const_cast decltype delete dynamic_cast explicit export final friend import module mutable namespace new noexcept not not_eq operator or or_eq override private protected public reinterpret_cast requires static_assert static_cast template this thread_local throw try typeid typename using virtual xor xor_eq"

///|
let cm_objc_keywords : String = "bycopy byref in inout oneway out self super atomic nonatomic retain copy readwrite readonly strong weak assign typeof nullable nonnull null_resettable _cmd @interface @implementation @end @protocol @encode @property @synthesize @dynamic @class @public @package @private @protected @required @optional @try @catch @finally @import @selector @encode @defs @synchronized @autoreleasepool @compatibility_alias @available"

///|
let cm_objc_builtins : String = "FOUNDATION_EXPORT FOUNDATION_EXTERN NS_INLINE NS_FORMAT_FUNCTION  NS_RETURNS_RETAINEDNS_ERROR_ENUM NS_RETURNS_NOT_RETAINED NS_RETURNS_INNER_POINTER NS_DESIGNATED_INITIALIZER NS_ENUM NS_OPTIONS NS_REQUIRES_NIL_TERMINATION NS_ASSUME_NONNULL_BEGIN NS_ASSUME_NONNULL_END NS_SWIFT_NAME NS_REFINED_FOR_SWIFT"

///|
let cm_c_blocks : String = "case do else for if switch while struct enum union"

///|
let cm_c_defs : String = "struct enum union"

///|
let cm_basic_c_types : @syntax.WordSet = word_set(
  "int long char short double float unsigned signed void bool",
)

///|
let cm_basic_objc_types : @syntax.WordSet = word_set(
  "SEL instancetype id Class Protocol BOOL",
)

///|
/// CodeMirror's `cTypes`: the basic types, and names ending in `_t`.
fn cm_c_type(word : StringView) -> Bool {
  cm_basic_c_types.contains(word) ||
  (
    word.length() > 2 &&
    word[word.length() - 2] == '_' &&
    word[word.length() - 1] == 't'
  )
}

///|
fn cm_objc_type(word : StringView) -> Bool {
  cm_c_type(word) || cm_basic_objc_types.contains(word)
}

///|
/// Ceylon: every name that starts with an upper-case letter is a type.
fn cm_ceylon_type(word : StringView) -> Bool {
  word.length() > 0 && word[0] is ('A'..<='Z')
}

///|
fn in_set(set : @syntax.WordSet) -> (StringView) -> Bool {
  word => set.contains(word)
}

///|
fn cm_words(dialect : Dialect) -> Words {
  let none = word_set("")
  match dialect {
    C =>
      {
        keywords: word_set(cm_c_keywords),
        types: cm_c_type,
        builtin: none,
        reserved: true,
        atoms: word_set("NULL true false"),
        blocks: word_set(cm_c_blocks),
        defs: word_set(cm_c_defs),
      }
    NesC =>
      {
        keywords: word_set(
          cm_c_keywords +
          " as atomic async call command component components configuration event generic implementation includes interface module new norace nx_struct nx_union post provides signal task uses abstract extends",
        ),
        types: cm_c_type,
        builtin: none,
        reserved: false,
        atoms: word_set("null true false"),
        blocks: word_set(cm_c_blocks),
        defs: none,
      }
    Glsl =>
      {
        keywords: word_set(
          "sampler1D sampler2D sampler3D samplerCube sampler1DShadow sampler2DShadow const attribute uniform varying break continue discard return for while do if else struct in out inout",
        ),
        types: in_set(
          word_set(
            "float int bool void vec2 vec3 vec4 ivec2 ivec3 ivec4 bvec2 bvec3 bvec4 mat2 mat3 mat4",
          ),
        ),
        // GLSL's built-in functions and `gl_` atoms: its indentation
        // reads no styles but the statement keywords.
        builtin: none,
        reserved: false,
        atoms: none,
        blocks: word_set("for while do if else struct"),
        defs: none,
      }
    Squirrel =>
      {
        keywords: word_set(
          "base break clone continue const default delete enum extends function in class foreach local resume return this throw typeof yield constructor instanceof static",
        ),
        types: cm_c_type,
        builtin: none,
        reserved: false,
        atoms: word_set("true false null"),
        blocks: word_set(
          "case catch class else for foreach if switch try while",
        ),
        defs: word_set("function local class"),
      }
    Cpp =>
      {
        keywords: word_set(cm_c_keywords + " " + cm_cpp_keywords),
        types: cm_c_type,
        builtin: none,
        reserved: true,
        atoms: word_set("true false NULL nullptr"),
        blocks: word_set(cm_c_blocks + " class try catch"),
        defs: word_set(cm_c_defs + " class namespace"),
      }
    ObjectiveC =>
      {
        keywords: word_set(cm_c_keywords + " " + cm_objc_keywords),
        types: cm_objc_type,
        builtin: word_set(cm_objc_builtins),
        reserved: true,
        atoms: word_set("YES NO NULL Nil nil true false nullptr"),
        blocks: word_set(
          cm_c_blocks +
          " @synthesize @try @catch @finally @autoreleasepool @synchronized",
        ),
        defs: word_set(
          cm_c_defs + " @interface @implementation @protocol @class",
        ),
      }
    ObjectiveCpp =>
      {
        keywords: word_set(
          cm_c_keywords + " " + cm_objc_keywords + " " + cm_cpp_keywords,
        ),
        types: cm_objc_type,
        builtin: word_set(cm_objc_builtins),
        reserved: true,
        atoms: word_set("YES NO NULL Nil nil true false nullptr"),
        blocks: word_set(
          cm_c_blocks +
          " @synthesize @try @catch @finally @autoreleasepool @synchronized class try catch",
        ),
        defs: word_set(
          cm_c_defs +
          " @interface @implementation @protocol @class class namespace",
        ),
      }
    Java =>
      {
        keywords: word_set(
          "abstract assert break case catch class const continue default do else enum extends final finally for goto if implements import instanceof interface native new package private protected public return static strictfp super switch synchronized this throw throws transient try volatile while @interface",
        ),
        types: in_set(
          word_set(
            "var byte short int long float double boolean char void Boolean Byte Character Double Float Integer Long Number Object Short String StringBuffer StringBuilder Void",
          ),
        ),
        builtin: none,
        reserved: false,
        atoms: word_set("true false null"),
        blocks: word_set("catch class do else finally for if switch try while"),
        defs: word_set("class interface enum @interface"),
      }
    CSharp =>
      {
        keywords: word_set(
          "abstract as async await base break case catch checked class const continue default delegate do else enum event explicit extern finally fixed for foreach goto if implicit in init interface internal is lock namespace new operator out override params private protected public readonly record ref required return sealed sizeof stackalloc static struct switch this throw try typeof unchecked unsafe using virtual void volatile while add alias ascending descending dynamic from get global group into join let orderby partial remove select set value var yield",
        ),
        types: in_set(
          word_set(
            "Action Boolean Byte Char DateTime DateTimeOffset Decimal Double Func Guid Int16 Int32 Int64 Object SByte Single String Task TimeSpan UInt16 UInt32 UInt64 bool byte char decimal double short int long object sbyte float string ushort uint ulong",
          ),
        ),
        builtin: none,
        reserved: false,
        atoms: word_set("true false null"),
        blocks: word_set(
          "catch class do else finally for foreach if struct switch try while",
        ),
        defs: word_set("class interface namespace record struct var"),
      }
    Kotlin =>
      {
        keywords: word_set(
          "package as typealias class interface this super val operator var fun for is in This throw return annotation break continue object if else while do try when !in !is as? file import where by get set abstract enum open inner override private public internal protected catch finally out final vararg reified dynamic companion constructor init sealed field property receiver param sparam lateinit data inline noinline tailrec external annotation crossinline const operator infix suspend actual expect setparam value",
        ),
        types: in_set(
          word_set(
            "Boolean Byte Character CharSequence Class ClassLoader Cloneable Comparable Compiler Double Exception Float Integer Long Math Number Object Package Pair Process Runtime Runnable SecurityManager Short StackTraceElement StrictMath String StringBuffer System Thread ThreadGroup ThreadLocal Throwable Triple Void Annotation Any BooleanArray ByteArray Char CharArray DeprecationLevel DoubleArray Enum FloatArray Function Int IntArray Lazy LazyThreadSafetyMode LongArray Nothing ShortArray Unit",
          ),
        ),
        builtin: none,
        reserved: false,
        atoms: word_set("true false null this"),
        blocks: word_set(
          "catch class do else finally for if where try while enum",
        ),
        defs: word_set("class val var object interface fun"),
      }
    // Scala opens no statements and reads no styles when indenting.
    Scala =>
      {
        keywords: none,
        types: _ => false,
        builtin: none,
        reserved: false,
        atoms: none,
        blocks: none,
        defs: none,
      }
    Dart =>
      {
        keywords: word_set(
          "this super static final const abstract class extends external factory implements mixin get native set typedef with enum throw rethrow assert break case continue default in return new deferred async await covariant try catch finally do else for if switch while import library export part of show hide is as extension on yield late required sealed base interface when",
        ),
        types: _ => false,
        builtin: word_set(
          "void bool num int double dynamic var String Null Never",
        ),
        reserved: false,
        atoms: word_set("true false null"),
        blocks: word_set("try catch finally do else for if switch while"),
        defs: none,
      }
    Ceylon =>
      {
        keywords: word_set(
          "abstracts alias assembly assert assign break case catch class continue dynamic else exists extends finally for function given if import in interface is let module new nonempty object of out outer package return satisfies super switch then this throw try value void while",
        ),
        types: cm_ceylon_type,
        builtin: word_set(
          "abstract actual aliased annotation by default deprecated doc final formal late license native optional sealed see serializable shared suppressWarnings tagged throws variable",
        ),
        reserved: false,
        atoms: word_set("true false null larger smaller equal empty finished"),
        blocks: word_set(
          "case catch class dynamic else finally for function if interface module new object switch try while",
        ),
        defs: word_set(
          "class dynamic function interface module object package value",
        ),
      }
  }
}
