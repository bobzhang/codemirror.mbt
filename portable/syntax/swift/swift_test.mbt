///|
fn show(source : String) -> String {
  @syntax.render(source, @swift.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|// Swift sample
        #|import Foundation
        #|/// Doc comment
        #|@available(iOS 15, *)
        #|public struct Point<T: Numeric>: Equatable {
        #|  var x: T, y: T
        #|  static let origin = Point(x: 0, y: 0)
        #|  mutating func move(by dx: T) { x += dx }
        #|}
        #|protocol Shape { var area: Double { get } }
        #|enum Result<Success, Failure: Error> { case success(Success), failure(Failure) }
        #|final class Circle: Shape {
        #|  private(set) var r: Double = 1.5e3
        #|  var area: Double { .pi * r * r }
        #|  init?(r: Double) { guard r > 0 else { return nil }; self.r = r }
        #|}
        #|let n = 0x1F + 0b1010 + 0o17 + 1_000
        #|let s = "Hello \(n) world\n"
        #|let multi = """
        #|  multi-line "quoted"
        #|  """
        #|/* block /* nested */ comment */
        #|func run() async throws -> [Int] { try await Task.sleep(nanoseconds: 1); return [1, 2].map { $0 * 2 } }
        #|#if DEBUG
        #|print(s)
        #|#endif
        #|
      ),
    ),
    content=(
      #|1|[comment // Swift sample]
      #|2|[keyword import] [meta Foundation]
      #|3|[comment+doc /// Doc comment]
      #|4|[meta @available][punctuation (][variable iOS] [number 15][punctuation ,] [operator *][punctuation )]
      #|5|[keyword public] [keyword struct] [type+declaration Point][punctuation <][type T][punctuation :] [type Numeric][punctuation >:] [type Equatable] [punctuation {]
      #|6|  [keyword var] [variable+declaration x][punctuation :] [type T][punctuation ,] [variable y][punctuation :] [type T]
      #|7|  [keyword static] [keyword let] [variable+declaration origin] [operator =] [type Point][punctuation (][variable x][punctuation :] [number 0][punctuation ,] [variable y][punctuation :] [number 0][punctuation )]
      #|8|  [keyword mutating] [keyword func] [function+declaration move][punctuation (][variable by] [variable dx][punctuation :] [type T][punctuation )] [punctuation {] [variable x] [operator +=] [variable dx] [punctuation }]
      #|9|[punctuation }]
      #|10|[keyword protocol] [type+declaration Shape] [punctuation {] [keyword var] [variable+declaration area][punctuation :] [type+builtin Double] [punctuation {] [keyword get] [punctuation }] [punctuation }]
      #|11|[keyword enum] [type+declaration Result][punctuation <][type Success][punctuation ,] [type Failure][punctuation :] [type+builtin Error][punctuation >] [punctuation {] [keyword case] [function success][punctuation (][type Success][punctuation ),] [function failure][punctuation (][type Failure][punctuation )] [punctuation }]
      #|12|[keyword final] [keyword class] [type+declaration Circle][punctuation :] [type Shape] [punctuation {]
      #|13|  [keyword private][punctuation (][keyword set][punctuation )] [keyword var] [variable+declaration r][punctuation :] [type+builtin Double] [operator =] [number 1.5e3]
      #|14|  [keyword var] [variable+declaration area][punctuation :] [type+builtin Double] [punctuation {] [punctuation .][property pi] [operator *] [variable r] [operator *] [variable r] [punctuation }]
      #|15|  [keyword init][operator ?][punctuation (][variable r][punctuation :] [type+builtin Double][punctuation )] [punctuation {] [keyword guard] [variable r] [operator >] [number 0] [keyword else] [punctuation {] [keyword return] [keyword nil] [punctuation };] [variable+builtin self][punctuation .][property r] [operator =] [variable r] [punctuation }]
      #|16|[punctuation }]
      #|17|[keyword let] [variable+declaration n] [operator =] [number 0x1F] [operator +] [number 0b1010] [operator +] [number 0o17] [operator +] [number 1_000]
      #|18|[keyword let] [variable+declaration s] [operator =] [string "Hello ][escape \(][variable n][escape )][string  world][escape \n][string "]
      #|19|[keyword let] [variable+declaration multi] [operator =] [string """]
      #|20|[string   multi-line "quoted"]
      #|21|[string   """]
      #|22|[comment /* block /* nested */ comment */]
      #|23|[keyword func] [function+declaration run][punctuation ()] [keyword async] [keyword throws] [operator ->] [punctuation [][type+builtin Int][punctuation ]] [punctuation {] [keyword try] [keyword await] [type Task][punctuation .][function sleep][punctuation (][variable nanoseconds][punctuation :] [number 1][punctuation );] [keyword return] [punctuation [][number 1][punctuation ,] [number 2][punctuation ].][function map] [punctuation {] [variable $0] [operator *] [number 2] [punctuation }] [punctuation }]
      #|24|[meta #if] [variable+readonly DEBUG]
      #|25|[function print][punctuation (][variable s][punctuation )]
      #|26|[meta #endif]
      #|27|
      #|
    ),
  )
}

///|
test "lines that carry state" {
  inspect(
    show(
      (
        #|let raw = #"raw \(not) \#(yes)"#
        #|/* outer /* inner
        #|still */ comment */
        #|let lines = """
        #|  value \(n + 1)
        #|  """
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration raw] [operator =] [string #"raw \(not) ][escape \#(][variable yes][escape )][string "#]
      #|2|[comment /* outer /* inner]
      #|3|[comment still */ comment */]
      #|4|[keyword let] [variable+declaration lines] [operator =] [string """]
      #|5|[string   value ][escape \(][variable n] [operator +] [number 1][escape )]
      #|6|[string   """]
      #|
    ),
  )
}
