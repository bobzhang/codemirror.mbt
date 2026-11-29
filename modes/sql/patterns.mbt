///|
priv enum Prefix {
  Hex
  HexString
  BinString
  Bin
  Number
  Charset
  Zeroless
  Dots
  Member
  OdbcSingle
  OdbcDouble
  DateSingle
  DateDouble
  Variable
  Client
}

///|
fn Prefix::match_length(self : Prefix, tail : StringView) -> Int32? {
  match self {
    Hex =>
      lexmatch tail with longest {
        (re"^[xX][0-9a-fA-F]+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    HexString =>
      lexmatch tail with longest {
        (re"^'[0-9a-fA-F]*'" as matched, after=_) => Some(matched.length())
        _ => None
      }
    BinString =>
      lexmatch tail with longest {
        (re"^'[01]*'" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Bin =>
      lexmatch tail with longest {
        (re"^b[01]+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Number =>
      lexmatch tail with longest {
        (re"^[0-9]*(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?" as matched, after=_) =>
          Some(matched.length())
      }
    Charset =>
      lexmatch tail with longest {
        (re"^[a-zA-Z][a-zA-Z0-9]*" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Zeroless =>
      lexmatch tail with longest {
        (re"^[0-9]+(?:[eE][+\-]?[0-9]+)?" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Dots =>
      lexmatch tail with longest {
        (re"^\.+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Member =>
      lexmatch tail with longest {
        (re"^[a-zA-Z0-9_$#]+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    OdbcSingle =>
      lexmatch tail with longest {
        (re"^ *(?:d|D|t|T|ts|TS) *'[^']*' *\}" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    OdbcDouble =>
      lexmatch tail with longest {
        (re"^ *(?:d|D|t|T|ts|TS) *\"[^\"]*\" *\}" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    DateSingle =>
      lexmatch tail with longest {
        (re"^ +'[^']*'" as matched, after=_) => Some(matched.length())
        _ => None
      }
    DateDouble =>
      lexmatch tail with longest {
        (re"^ +\"[^\"]*\"" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Variable =>
      lexmatch tail with longest {
        (re"^[a-zA-Z0-9$._]+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Client =>
      lexmatch tail with longest {
        (re"^[a-zA-Z.#!?]" as matched, after=_) => Some(matched.utf16_len())
        _ => None
      }
  }
}
