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
/// empty name or alias.
#alias(new, pending_deprecated="Use `Language(...)` instead")
pub fn Language::Language(
  name : String,
  aliases~ : ReadOnlyArray[String] = [],
  build~ : ((String) -> Tokenizer?) -> Tokenizer,
) -> Language {
  guard name != "" else { abort("a language needs a name") }
  for other in aliases {
    guard other != "" else { abort("\{name} has an empty alias") }
  }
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
/// The languages a host chose, looked up by name. A registry never changes
/// once made, so one can be shared.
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
/// Raises `NameClash` when two languages, or a language and another's
/// alias, share a name: which one the name meant would otherwise depend on
/// the order of the list. The same language listed twice is a clash too. A
/// language may repeat its own name among its aliases.
pub fn Registry::new(
  languages : ArrayView[Language],
) -> Registry raise NameClash {
  let by_name : Map[String, Language] = Map([])
  for language in languages {
    let names = [language.name]
    for other in language.aliases {
      names.push(other)
    }
    let own : Array[String] = []
    for name in names {
      let key = name.to_lower()
      if own.contains(key) {
        continue
      }
      if by_name.get(key) is Some(owner) {
        raise NameClash(name~, first=owner.name, second=language.name)
      }
      own.push(key)
      by_name[key] = language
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
  self.build(name, [])
}

///|
/// Build the language `name` names, unless it is in `building`: the
/// languages whose `build` is running further up this call, so a cycle of
/// eager lookups ends. The stack belongs to one call to `tokenizer`, so the
/// registry itself stays immutable.
fn Registry::build(
  self : Registry,
  name : String,
  building : Array[String],
) -> Tokenizer? {
  guard self.by_name.get(name.to_lower()) is Some(language) else { return None }
  guard !building.contains(language.name) else { return None }
  building.push(language.name)
  let tokenizer = (language.build)(inner => {
    // While any build of this call is running, the lookup is eager and
    // sees the stack; once the outermost build has returned, the stack is
    // empty for good and a mode's lookups start one of their own.
    let stack = if building.is_empty() { [] } else { building }
    self.build(inner, stack)
  })
  ignore(building.pop())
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
