///|
/// What a reserved word is.
priv enum Word {
  /// A keyword, and what it makes of the next name.
  Keyword(Expect)
  /// `public` and the like: `public Name(` declares a constructor.
  Modifier
  New
  /// A keyword that stands for a type: `auto`, `var`.
  TypeKeyword
  BuiltinType
  /// `true`, `false`, `null`: keywords.
  Literal
  /// `NULL`, `YES`: built-in constants.
  Constant
  BuiltinVariable
  BuiltinFunction
  /// `this` and `self`.
  SelfName
}

///|
/// What `@` starts.
priv enum At {
  /// `@Name` is an annotation.
  Annotation
  /// `@name` is a name that may be a keyword (C#).
  VerbatimName
  /// Objective-C: `@interface`, `@"string"`, `@42`, `@[...]`.
  ObjectiveC
  Plain
}

///|
/// A dialect, fixed when the mode is built.
priv struct Config {
  name : String
  dialect : Dialect
  words : Map[String, Word]
  at : At
  /// `#` directives at the start of a line.
  preprocessor : Bool
  /// `#` starts a line comment (Squirrel).
  hash_comments : Bool
  nested_comments : Bool
  /// A string continues on the next line after a final `\` (C).
  continuation : Bool
  /// C string and character prefixes: `L"`, `u8"`, `u'`.
  c_strings : Bool
  /// `'c'` is a character; otherwise `'` starts a string (Dart).
  characters : Bool
  /// C++: `R"(raw)"` and `1'000`.
  digit_quotes : Bool
  /// Names may contain `$`.
  dollar_names : Bool
  /// `ns::name` qualifiers.
  namespaces : Bool
  /// Declarations start with their type: `int x`, `String name(`.
  type_first : Bool
  /// `PascalCase` names are types.
  pascal_types : Bool
  /// Every capitalized name is a type (Ceylon).
  upper_types : Bool
  /// `size_t`-style names are types; `__name` and `_Name` are reserved.
  c_types : Bool
  /// `Name(` builds a `Name`.
  constructor_calls : Bool
  /// `*` and `&` after a type are part of it.
  pointers : Bool
  /// `?` after a type is part of it.
  nullable : Bool
  /// `->` reaches a member.
  arrow_member : Bool
  /// `name {` calls `name` with a lambda (Kotlin, Scala).
  trailing_lambdas : Bool
}

///|
fn words(groups : Array[(String, Word)]) -> Map[String, Word] {
  let out : Map[String, Word] = Map([])
  for group in groups {
    let (list, kind) = group
    for w in list.split(" ") {
      if w != "" {
        out[w.to_owned()] = kind
      }
    }
  }
  out
}

///|
let c_keywords : String = "auto if break case register continue return default do sizeof static else switch extern typedef for goto while const volatile inline restrict asm fortran _Alignas _Alignof _Atomic _Generic _Noreturn _Static_assert _Thread_local alignas alignof static_assert thread_local typeof"

///|
let c_types : String = "int long char short double float unsigned signed void bool _Bool _Complex _Imaginary"

///|
let cpp_keywords : String = "and and_eq audit axiom bitand bitor catch compl concept const_cast consteval constexpr constinit co_await co_return co_yield decltype delete dynamic_cast export final friend import module mutable noexcept not not_eq operator or or_eq override reinterpret_cast requires static_cast template thread_local throw try typeid typename virtual xor xor_eq"

///|
let objc_keywords : String = "bycopy byref in inout oneway out super atomic nonatomic retain copy readwrite readonly strong weak assign nullable nonnull null_resettable _cmd @end @encode @property @synthesize @dynamic @public @package @private @protected @required @optional @try @catch @finally @selector @defs @synchronized @autoreleasepool @compatibility_alias @available"

///|
let objc_builtins : String = "FOUNDATION_EXPORT FOUNDATION_EXTERN NS_INLINE NS_FORMAT_FUNCTION NS_RETURNS_RETAINED NS_ERROR_ENUM NS_RETURNS_NOT_RETAINED NS_RETURNS_INNER_POINTER NS_DESIGNATED_INITIALIZER NS_ENUM NS_OPTIONS NS_REQUIRES_NIL_TERMINATION NS_ASSUME_NONNULL_BEGIN NS_ASSUME_NONNULL_END NS_SWIFT_NAME NS_REFINED_FOR_SWIFT NSLog"

///|
fn c_words() -> Array[(String, Word)] {
  [
    (c_keywords, Keyword(Nothing)),
    ("struct union enum", Keyword(TypeName)),
    (c_types, BuiltinType),
    ("true false nullptr", Literal),
    ("NULL __FILE__ __LINE__ __func__ __DATE__ __TIME__", Constant),
  ]
}

///|
fn cpp_words() -> Array[(String, Word)] {
  [
    ..c_words(),
    (cpp_keywords, Keyword(Nothing)),
    ("class", Keyword(TypeName)),
    ("namespace using", Keyword(Path)),
    ("public private protected explicit", Modifier),
    ("new", New),
    ("auto", TypeKeyword),
    ("wchar_t char8_t char16_t char32_t", BuiltinType),
    ("this", SelfName),
  ]
}

///|
fn objc_words() -> Array[(String, Word)] {
  [
    (objc_keywords, Keyword(Nothing)),
    ("@interface @implementation @protocol @class", Keyword(TypeName)),
    ("@import", Keyword(Path)),
    ("SEL instancetype id Class Protocol BOOL", BuiltinType),
    ("YES NO nil Nil", Literal),
    (objc_builtins, BuiltinFunction),
    ("self super", SelfName),
  ]
}

///|
fn config(dialect : Dialect) -> Config {
  let base : Config = {
    name: "",
    dialect,
    words: Map([]),
    at: Plain,
    preprocessor: false,
    hash_comments: false,
    nested_comments: false,
    continuation: false,
    c_strings: false,
    characters: true,
    digit_quotes: false,
    dollar_names: true,
    namespaces: false,
    type_first: true,
    pascal_types: true,
    upper_types: false,
    c_types: false,
    constructor_calls: true,
    pointers: false,
    nullable: false,
    arrow_member: false,
    trailing_lambdas: false,
  }
  let c_family : Config = {
    ..base,
    preprocessor: true,
    continuation: true,
    c_strings: true,
    pascal_types: false,
    c_types: true,
    constructor_calls: false,
    pointers: true,
    arrow_member: true,
  }
  match dialect {
    C => { ..c_family, name: "c", words: words(c_words()), }
    Cpp =>
      {
        ..c_family,
        name: "cpp",
        words: words(cpp_words()),
        digit_quotes: true,
        namespaces: true,
        pascal_types: true,
      }
    ObjectiveC =>
      {
        ..c_family,
        name: "objective-c",
        words: words([..c_words(), ..objc_words()]),
        at: ObjectiveC,
        pascal_types: true,
      }
    ObjectiveCpp =>
      {
        ..c_family,
        name: "objective-c++",
        words: words([..cpp_words(), ..objc_words()]),
        at: ObjectiveC,
        digit_quotes: true,
        namespaces: true,
        pascal_types: true,
      }
    Glsl =>
      {
        ..c_family,
        name: "glsl",
        words: words([
          (
            "attribute const uniform varying buffer shared coherent volatile restrict readonly writeonly layout centroid flat smooth noperspective patch sample break continue do for while switch case default if else subroutine in out inout invariant precise discard return precision highp mediump lowp",
            Keyword(Nothing),
          ),
          ("struct", Keyword(TypeName)),
          (
            "float double int uint bool void vec2 vec3 vec4 ivec2 ivec3 ivec4 uvec2 uvec3 uvec4 bvec2 bvec3 bvec4 dvec2 dvec3 dvec4 mat2 mat3 mat4 mat2x2 mat2x3 mat2x4 mat3x2 mat3x3 mat3x4 mat4x2 mat4x3 mat4x4 sampler1D sampler2D sampler3D samplerCube sampler1DShadow sampler2DShadow sampler2DArray samplerCubeShadow",
            BuiltinType,
          ),
          (
            "radians degrees sin cos tan asin acos atan pow exp log exp2 log2 sqrt inversesqrt abs sign floor ceil fract mod min max clamp mix step smoothstep length distance dot cross normalize ftransform faceforward reflect refract matrixCompMult lessThan lessThanEqual greaterThan greaterThanEqual equal notEqual any all not texture texture1D texture1DProj texture1DLod texture1DProjLod texture2D texture2DProj texture2DLod texture2DProjLod texture3D texture3DProj texture3DLod texture3DProjLod textureCube textureCubeLod shadow1D shadow2D shadow1DProj shadow2DProj shadow1DLod shadow2DLod shadow1DProjLod shadow2DProjLod dFdx dFdy fwidth noise1 noise2 noise3 noise4",
            BuiltinFunction,
          ),
          ("true false", Literal),
          (
            "gl_Position gl_PointSize gl_ClipDistance gl_FragCoord gl_FrontFacing gl_PointCoord gl_FragColor gl_FragData gl_FragDepth gl_VertexID gl_InstanceID gl_PrimitiveID gl_Layer gl_ViewportIndex gl_SampleID gl_SamplePosition gl_SampleMask gl_Normal gl_Vertex gl_Color gl_SecondaryColor gl_MultiTexCoord0 gl_MultiTexCoord1 gl_TexCoord gl_ModelViewMatrix gl_ProjectionMatrix gl_ModelViewProjectionMatrix gl_NormalMatrix gl_TextureMatrix gl_LightSource gl_FogCoord gl_FogFragCoord gl_FrontColor gl_BackColor gl_ClipVertex gl_DepthRange gl_MaxLights gl_MaxTextureUnits gl_MaxDrawBuffers",
            BuiltinVariable,
          ),
        ]),
        continuation: false,
        c_types: false,
        pointers: false,
        arrow_member: false,
      }
    NesC =>
      {
        ..c_family,
        name: "nesc",
        words: words(
          [
            ..c_words(),
            (
              "as atomic async call command component components configuration event generic implementation includes interface module new norace post provides signal task uses abstract extends",
              Keyword(Nothing),
            ),
            ("nx_struct nx_union", Keyword(TypeName)),
          ],
        ),
      }
    Java =>
      {
        ..base,
        name: "java",
        words: words([
          (
            "abstract assert break case catch const continue default do else extends final finally for goto if implements instanceof native non-sealed permits return sealed static strictfp super switch synchronized throw throws transient try volatile while yield when",
            Keyword(Nothing),
          ),
          ("class interface enum record @interface", Keyword(TypeName)),
          ("package import", Keyword(Path)),
          ("public private protected", Modifier),
          ("new", New),
          ("var", TypeKeyword),
          (
            "byte short int long float double boolean char void Boolean Byte Character Double Float Integer Long Number Object Short String StringBuffer StringBuilder Void",
            BuiltinType,
          ),
          ("true false null", Literal),
          ("this", SelfName),
        ]),
        at: Annotation,
      }
    CSharp =>
      {
        ..base,
        name: "csharp",
        words: words([
          (
            "abstract as async await base break case catch checked const continue default do else event explicit extern finally fixed for foreach goto if implicit in init is lock operator out override params readonly ref required return sealed sizeof stackalloc static switch throw try typeof unchecked unsafe virtual volatile while add alias ascending descending from get global group into join let orderby partial remove select set value yield when where with nameof not and or file scoped managed unmanaged",
            Keyword(Nothing),
          ),
          ("class interface struct enum record delegate", Keyword(TypeName)),
          ("namespace using", Keyword(Path)),
          ("public private protected internal", Modifier),
          ("new", New),
          ("var dynamic", TypeKeyword),
          (
            "bool byte char decimal double short int long object sbyte float string ushort uint ulong nint nuint void Action Boolean Byte Char DateTime DateTimeOffset Decimal Double Func Guid Int16 Int32 Int64 Object SByte Single String Task TimeSpan UInt16 UInt32 UInt64",
            BuiltinType,
          ),
          ("true false null", Literal),
          ("this", SelfName),
        ]),
        at: VerbatimName,
        preprocessor: true,
        dollar_names: false,
        constructor_calls: false,
        nullable: true,
      }
    Kotlin =>
      {
        ..base,
        name: "kotlin",
        words: words([
          (
            "as typealias super operator for is in This throw return annotation break continue if else while do try when file where by get set abstract enum open inner override private public internal protected catch finally out final vararg reified dynamic companion constructor init sealed field property receiver param sparam lateinit data inline noinline tailrec external crossinline const infix suspend actual expect setparam value",
            Keyword(Nothing),
          ),
          ("class interface object typealias", Keyword(TypeName)),
          ("fun", Keyword(FunctionName)),
          ("val var", Keyword(BindingName)),
          ("package import", Keyword(Path)),
          (
            "Boolean Byte Char CharSequence Double Float Int Long Short String Unit Any Nothing Array BooleanArray ByteArray CharArray DoubleArray FloatArray IntArray LongArray ShortArray Comparable Enum Function Lazy Pair Triple Throwable Exception Number List MutableList Map MutableMap Set MutableSet Sequence",
            BuiltinType,
          ),
          ("true false null", Literal),
          ("this", SelfName),
        ]),
        at: Annotation,
        nested_comments: true,
        type_first: false,
        trailing_lambdas: true,
        dollar_names: false,
        nullable: true,
      }
    Scala =>
      {
        ..base,
        name: "scala",
        words: words([
          (
            "abstract case catch do else extends final finally for forSome if implicit lazy match override private protected return sealed super throw try while with yield _ given using then export extension derives opaque inline transparent end",
            Keyword(Nothing),
          ),
          ("class trait object enum type", Keyword(TypeName)),
          ("def", Keyword(FunctionName)),
          ("val var", Keyword(BindingName)),
          ("package import", Keyword(Path)),
          ("new", New),
          (
            "AnyVal Any AnyRef Array BigDecimal BigInt Boolean Byte Char Double Either Float Int Iterable Iterator List Long Map Nil None Nothing Null Option Seq Set Short Some String Unit Vector",
            BuiltinType,
          ),
          ("true false null", Literal),
          ("this", SelfName),
        ]),
        at: Annotation,
        nested_comments: true,
        type_first: false,
        trailing_lambdas: true,
        dollar_names: false,
      }
    Dart =>
      {
        ..base,
        name: "dart",
        words: words([
          (
            "abstract as assert async await base break case catch const continue covariant default deferred do else export extends external factory final finally for get hide if implements import in interface is late library of on operator part required rethrow return sealed set show static super switch sync throw try while with yield when",
            Keyword(Nothing),
          ),
          ("class enum mixin extension typedef", Keyword(TypeName)),
          ("new", New),
          ("var", TypeKeyword),
          (
            "void bool num int double dynamic String Null Never Object Function List Map Set Iterable Future Stream Symbol Type Record",
            BuiltinType,
          ),
          ("true false null", Literal),
          ("this", SelfName),
        ]),
        at: Annotation,
        nested_comments: true,
        characters: false,
        nullable: true,
      }
    Squirrel =>
      {
        ..base,
        name: "squirrel",
        words: words([
          (
            "base break case catch clone const constructor continue default delete else extends for foreach if in instanceof resume return static switch throw try typeof while yield rawcall",
            Keyword(Nothing),
          ),
          ("class enum", Keyword(TypeName)),
          ("function", Keyword(FunctionName)),
          ("local", Keyword(BindingName)),
          ("true false null", Literal),
          ("__LINE__ __FILE__", Constant),
          ("this", SelfName),
        ]),
        hash_comments: true,
        type_first: false,
        pascal_types: false,
        constructor_calls: false,
      }
    Ceylon =>
      {
        ..base,
        name: "ceylon",
        words: words([
          (
            "abstracts alias assembly assert assign break case catch continue dynamic else exists extends finally for given if in is let module new nonempty of out return satisfies super switch then throw try while",
            Keyword(Nothing),
          ),
          ("class interface object alias", Keyword(TypeName)),
          ("function", Keyword(FunctionName)),
          ("value", Keyword(BindingName)),
          ("import package", Keyword(Path)),
          (
            "abstract actual aliased annotation by default deprecated doc final formal late license native optional sealed see serializable shared suppressWarnings tagged throws variable",
            Modifier,
          ),
          ("void", TypeKeyword),
          ("true false null", Literal),
          ("larger smaller equal empty finished", Constant),
          ("this outer", SelfName),
        ]),
        at: Annotation,
        upper_types: true,
        pascal_types: false,
      }
  }
}
