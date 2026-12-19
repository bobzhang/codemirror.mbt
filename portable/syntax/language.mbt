///|
/// A language a `Registry` can highlight: its name, the other names it
/// answers to, and how to build a tokenizer for it.
///
/// `build` gets the registry's own lookup, so a mode that embeds other
/// languages, as Markdown fences and MoonBit's `// language` blocks do,
/// finds them among the languages the same host chose. Other modes ignore
/// it. A `Language` is a recipe, not a tokenizer: it holds no states, and
/// each call to `build` makes a new tokenizer with its own.
///
/// Each language package exports its languages as `languages()`.
pub(all) struct Language {
  name : String
  aliases : ReadOnlyArray[String]
  build : ((String) -> Tokenizer?) -> Tokenizer
}

///|
/// The languages a host chose, looked up by name.
///
/// A host lists only the languages it needs, so the rest stay out of its
/// bundle; a block that names any other language stays plain.
struct Registry {
  languages : Array[Language]
  by_name : Map[String, Language]
}

///|
/// A registry of `languages`. Names are matched ASCII case-insensitively.
///
/// Aborts when two languages, or a language and an alias, share a name:
/// which one a name meant would otherwise depend on the order of the list.
pub fn Registry::new(languages : ArrayView[Language]) -> Registry {
  let by_name : Map[String, Language] = Map([])
  fn add(name : String, language : Language) {
    let key = name.to_lower()
    if by_name.get(key) is Some(other) {
      abort(
        "the name \{name} belongs to both \{other.name} and \{language.name}",
      )
    }
    by_name[key] = language
  }

  for language in languages {
    add(language.name, language)
    for other in language.aliases {
      add(other, language)
    }
  }
  { languages: languages.to_owned(), by_name, }
}

///|
/// A new tokenizer for the language `name` names, or `None` when this
/// registry has no such language.
///
/// Each call builds a new tokenizer with its own table of interned states,
/// and the languages it embeds are built for it alone. Give each document
/// its own tokenizer and drop it with the document, so the states a
/// document produced do not outlive it.
pub fn Registry::tokenizer(self : Registry, name : String) -> Tokenizer? {
  guard self.by_name.get(name.to_lower()) is Some(language) else { return None }
  Some((language.build)(name => self.tokenizer(name)))
}

///|
/// Every name `tokenizer` accepts: each language's name, then its aliases,
/// in the order the languages were given.
pub fn Registry::names(self : Registry) -> Array[String] {
  let names = []
  for language in self.languages {
    names.push(language.name)
    for other in language.aliases {
      names.push(other)
    }
  }
  names
}

///|
/// The languages, in the order they were given.
pub fn Registry::languages(self : Registry) -> ArrayView[Language] {
  self.languages[:]
}
