///|
/// A language a `Registry` can highlight: its name, the other names it
/// answers to, and how to build a tokenizer for it.
///
/// `build` gets the registry's own lookup, so a mode that embeds other
/// languages, as Markdown fences and MoonBit's `// language` blocks do,
/// finds them among the languages the same host chose. Other modes ignore
/// it. Call the lookup when a block needs its language, from the mode's
/// line function, not while building: a language the registry is still
/// building resolves to `None`, so a cycle of eager lookups ends in plain
/// text instead of recursing.
///
/// A `Language` is a recipe, not a tokenizer: it holds no states, and each
/// call to `build` makes a new tokenizer with its own. Each language
/// package exports its languages as `languages()`.
pub struct Language {
  name : String
  aliases : ReadOnlyArray[String]
  build : ((String) -> Tokenizer?) -> Tokenizer
}

///|
/// A language called `name`, also answering to `aliases`. Aborts on an
/// empty name.
pub fn Language::new(
  name : String,
  aliases~ : ReadOnlyArray[String] = [],
  build~ : ((String) -> Tokenizer?) -> Tokenizer,
) -> Language {
  guard name != "" else { abort("a language needs a name") }
  { name, aliases, build, }
}

///|
/// Two languages given to `Registry::new` claim one name, ignoring ASCII
/// case: `name` belongs to both `first` and `second`.
#derive(Debug)
pub(all) suberror NameClash {
  NameClash(name~ : String, first~ : String, second~ : String)
}

///|
pub impl Show for NameClash with fn output(self, logger) {
  let NameClash(name~, first~, second~) = self
  logger.write_string("the name \{name} belongs to both \{first} and \{second}")
}

///|
/// The languages a host chose, looked up by name.
///
/// A host lists only the languages it needs, so the rest stay out of its
/// bundle; a block that names any other language stays plain.
struct Registry {
  languages : Array[Language]
  by_name : Map[String, Language]
  // The languages whose `build` is running, so an eager lookup cycle ends.
  // Empty between calls to `tokenizer`.
  building : Array[String]
}

///|
/// A registry of `languages`. Names are matched ASCII case-insensitively.
///
/// Raises `NameClash` when two languages, or a language and another's
/// alias, share a name: which one the name meant would otherwise depend on
/// the order of the list. A language may repeat its own name.
pub fn Registry::new(
  languages : ArrayView[Language],
) -> Registry raise NameClash {
  let by_name : Map[String, Language] = Map([])
  for language in languages {
    let names = [language.name]
    for other in language.aliases {
      names.push(other)
    }
    for name in names {
      let key = name.to_lower()
      if by_name.get(key) is Some(owner) && !physical_equal(owner, language) {
        raise NameClash(name~, first=owner.name, second=language.name)
      }
      by_name[key] = language
    }
  }
  { languages: languages.to_owned(), by_name, building: [], }
}

///|
/// A new tokenizer for the language `name` names, or `None` when this
/// registry has no such language, or is building it already (see
/// `Language`).
///
/// Each call builds a new tokenizer with its own table of interned states,
/// and the languages it embeds are built for it alone. Give each document
/// its own tokenizer and drop it with the document, so the states a
/// document produced do not outlive it.
pub fn Registry::tokenizer(self : Registry, name : String) -> Tokenizer? {
  guard self.by_name.get(name.to_lower()) is Some(language) else { return None }
  guard !self.building.contains(language.name) else { return None }
  self.building.push(language.name)
  let tokenizer = (language.build)(name => self.tokenizer(name))
  ignore(self.building.pop())
  Some(tokenizer)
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
