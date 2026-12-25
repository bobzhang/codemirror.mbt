///|
/// A fixed set of words that tells whether a `StringView` is one of them
/// without allocating.
///
/// Modes classify an identifier by looking it up in a set built once, as a
/// package-level `let`, instead of matching it against a long string
/// pattern. Such a `match` compiles to a decision tree over every
/// character, which costs hundreds of kilobytes on the JavaScript backend
/// when the list is long.
struct WordSet {
  words : WordMap[Unit]
}

///|
/// The set of `words`.
#alias(new, pending_deprecated="Use `WordSet(...)` instead")
pub fn WordSet::WordSet(words : ReadOnlyArray[String]) -> WordSet {
  { words: WordMap::new([(words, ())]), }
}

///|
/// Whether `word` is in the set, compared code unit by code unit.
pub fn WordSet::contains(self : WordSet, word : StringView) -> Bool {
  self.words.get(word) is Some(_)
}

///|
/// A fixed table from words to values, the multi-way form of `WordSet`.
///
/// An open-addressing hash table with a hash cheaper than `Hash`'s, which
/// keeps each slot's hash so that a probe compares strings only when the
/// hashes agree. A filter by first code unit and length turns most other
/// identifiers away before hashing, as the first levels of the decision
/// tree of a `match` would.
struct WordMap[V] {
  /// Per first code unit modulo 128, a bit per length (lengths from 31 on
  /// share the last bit) that some word with that first code unit has.
  filter : FixedArray[Int32]
  /// Per slot, one more than the index of its word, or 0 when it is empty.
  /// The length is a power of two, at least twice the number of words.
  slots : FixedArray[Int32]
  /// Per slot, the hash of its word.
  hashes : FixedArray[Int32]
  words : FixedArray[String]
  values : FixedArray[V]
}

///|
/// The table that gives each group's words the group's value. A word in
/// more than one group takes the value of the first, as with the arms of a
/// `match`.
#alias(new, pending_deprecated="Use `WordMap(...)` instead")
pub fn[V] WordMap::WordMap(
  groups : ReadOnlyArray[(ReadOnlyArray[String], V)],
) -> WordMap[V] {
  let mut count = 0
  for group in groups {
    count += group.0.length()
  }
  let mut size = 1
  while size < count * 2 {
    size *= 2
  }
  let filter = FixedArray::make(128, 0)
  let slots = FixedArray::make(size, 0)
  let hashes = FixedArray::make(size, 0)
  let words = []
  let values = []
  for group in groups {
    let (group_words, value) = group
    for word in group_words {
      let h = hash(word)
      let mut i = h & (size - 1)
      while slots[i] != 0 && words[slots[i] - 1] != word {
        i = (i + 1) & (size - 1)
      }
      if slots[i] == 0 {
        filter[first(word)] = filter[first(word)] | length_bit(word)
        words.push(word)
        values.push(value)
        slots[i] = words.length()
        hashes[i] = h
      }
    }
  }
  {
    filter,
    slots,
    hashes,
    words: FixedArray::from_array(words),
    values: FixedArray::from_array(values),
  }
}

///|
/// The value of `word`, or `None` when the table does not have it.
pub fn[V] WordMap::get(self : WordMap[V], word : StringView) -> V? {
  // `first` is below 128, the length of `filter`.
  if (self.filter.unsafe_get(first(word)) & length_bit(word)) == 0 {
    return None
  }
  let h = hash(word)
  let mask = self.slots.length() - 1
  // `slots` has a free slot, and every index below is masked or was stored
  // as one more than an index into `words` and `values`.
  for i = h & mask; ; i = (i + 1) & mask {
    let slot = self.slots.unsafe_get(i)
    if slot == 0 {
      return None
    }
    if self.hashes.unsafe_get(i) == h &&
      word.equal_to_string(self.words.unsafe_get(slot - 1)) {
      return Some(self.values.unsafe_get(slot - 1))
    }
  }
}

///|
/// The first code unit modulo 128, or 0 for the empty word.
fn first(word : StringView) -> Int32 {
  if word.length() == 0 {
    0
  } else {
    word.unsafe_get(0).to_int() & 127
  }
}

///|
/// The bit of `filter` for the length of `word`.
fn length_bit(word : StringView) -> Int32 {
  1 << word.length().min(31)
}

///|
/// A hash of the length and the first, middle and last code units, which
/// costs the same for every word. Words that share all four only probe
/// further.
fn hash(word : StringView) -> Int32 {
  let n = word.length()
  guard n > 0 else { return 0 }
  let h = (n * -1640531535) ^
    (word.unsafe_get(0).to_int() * -2048144789) ^
    (word.unsafe_get(n / 2).to_int() * 668265263) ^
    (word.unsafe_get(n - 1).to_int() * -1028477387)
  h ^ (h >> 15)
}
