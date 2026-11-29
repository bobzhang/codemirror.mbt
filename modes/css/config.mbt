// CSS mode, with SCSS, Less and GSS dialects (port of mode/css/css.js).

///|
fn set_of(words : Array[String]) -> Map[String, Bool] {
  let m = Map([])
  for w in words {
    m[w.to_lower()] = true
  }
  m
}

///|
let document_types : Map[String, Bool] = set_of(document_types_list)

///|
let media_types : Map[String, Bool] = set_of(media_types_list)

///|
let media_features : Map[String, Bool] = set_of(media_features_list)

///|
let media_value_keywords : Map[String, Bool] = set_of(media_value_keywords_list)

///|
let property_keywords : Map[String, Bool] = set_of(property_keywords_list)

///|
let non_standard_property_keywords : Map[String, Bool] = set_of(
  non_standard_property_keywords_list,
)

///|
let font_properties : Map[String, Bool] = set_of(font_properties_list)

///|
let counter_descriptors : Map[String, Bool] = set_of(counter_descriptors_list)

///|
let color_keywords : Map[String, Bool] = set_of(color_keywords_list)

///|
let value_keywords : Map[String, Bool] = set_of(value_keywords_list)

///|
/// All CSS keywords (used for completion).
pub fn all_words() -> Array[String] {
  let out = []
  for
    l in [
      document_types_list, media_types_list, media_features_list, media_value_keywords_list,
      property_keywords_list, non_standard_property_keywords_list, color_keywords_list,
      value_keywords_list,
    ] {
    for w in l {
      out.push(w)
    }
  }
  out
}

///|
#derive(Eq)
pub(all) enum Dialect {
  Css
  Scss
  Less
  Gss
}

///|
priv struct CssConf {
  dialect : Dialect
  inline : Bool
  indent_unit : Int32
  document_types : Map[String, Bool]
  media_types : Map[String, Bool]
  media_features : Map[String, Bool]
  media_value_keywords : Map[String, Bool]
  property_keywords : Map[String, Bool]
  non_standard_property_keywords : Map[String, Bool]
  font_properties : Map[String, Bool]
  counter_descriptors : Map[String, Bool]
  color_keywords : Map[String, Bool]
  value_keywords : Map[String, Bool]
  allow_nested : Bool
  supports_at_component : Bool
  highlight_non_standard : Bool
  // Closure-level variables of the original parser.
  mut ty : String?
}

///|
fn configuration(
  dialect : Dialect,
  inline : Bool,
  indent_unit : Int32,
  allow_nested : Bool,
  highlight_non_standard : Bool,
) -> CssConf {
  let empty : Map[String, Bool] = Map([])
  {
    dialect,
    inline,
    indent_unit,
    document_types: if dialect is (Css | Gss) {
      document_types
    } else {
      empty
    },
    media_types,
    media_features,
    media_value_keywords: if dialect is Gss {
      empty
    } else {
      media_value_keywords
    },
    property_keywords,
    non_standard_property_keywords,
    font_properties,
    counter_descriptors: if dialect is (Css | Gss) {
      counter_descriptors
    } else {
      empty
    },
    color_keywords,
    value_keywords,
    allow_nested: dialect is (Scss | Less) || allow_nested,
    supports_at_component: dialect is Gss,
    highlight_non_standard,
    ty: None,
  }
}

///|
let property_prefixes : Set[String] = {
  let prefixes = Set([])
  for word in property_keywords_list {
    for i in 1..<word.length() {
      if word[i] == '-' {
        prefixes.insert(word[:i].to_owned())
      }
    }
  }
  prefixes
}

///|
/// Default CSS word lists used by the indented Sass syntax.
pub(all) enum KeywordGroup {
  Property
  PropertyPrefix
  Color
  Value
  FontProperty
}

///|
/// Look up a lowercase CSS spelling in the specified built-in keyword group.
///
/// ```mbt check
/// test {
///   assert_true(@css.has_keyword(Property, "font-size"))
///   assert_true(@css.has_keyword(Color, "red"))
///   assert_true(@css.has_keyword(PropertyPrefix, "border-top"))
/// }
/// ```
pub fn has_keyword(group : KeywordGroup, word : String) -> Bool {
  match group {
    Property => property_keywords.contains(word)
    PropertyPrefix => property_prefixes.contains(word)
    Color => color_keywords.contains(word)
    Value => value_keywords.contains(word)
    FontProperty => font_properties.contains(word)
  }
}
