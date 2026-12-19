///|
/// Print `[[language, sample], ...]` for every golden case, in order.
fn main {
  let cases : Array[Json] = @corpus.all_cases.map(case => {
    let (language, sample) = case
    Json::array([Json::string(language), Json::string(sample)])
  })
  println(Json::array(cases).stringify())
}
