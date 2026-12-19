///|
fn show(source : String) -> String {
  @syntax.render(source, @haskell.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|-- comment
        #|{- block {- nested -} -}
        #|{-# LANGUAGE GADTs #-}
        #|module Main where
        #|import qualified Data.Map as M
        #|-- | The entry point.
        #|main :: IO ()
        #|main = do
        #|  let xs = [1, 0x1F, 0o17, 2.5e3] ++ map (*2) [3..5]
        #|  putStrLn "hello\n\
        #|  \world" >> print 'c'
        #|  M.foo x' `elem` ys
        #|data Shape = Circle Double | Square { side :: Double }
        #|f ('\'', y) = y `div` 2 --> 3
      ),
    ),
    content=(
      #|1|[comment -- comment]
      #|2|[comment {- block {- nested -} -}]
      #|3|[meta {-# LANGUAGE GADTs #-}]
      #|4|[keyword module] [type Main] [keyword where]
      #|5|[keyword import] [keyword qualified] [meta Data.][type Map] [keyword as] [type M]
      #|6|[comment+doc -- | The entry point.]
      #|7|[variable+declaration main] [operator ::] [type+builtin IO] [punctuation ()]
      #|8|[variable+declaration main] [operator =] [keyword do]
      #|9|  [keyword let] [variable+declaration xs] [operator =] [punctuation [][number 1][punctuation ,] [number 0x1F][punctuation ,] [number 0o17][punctuation ,] [number 2.5e3][punctuation ]] [operator ++] [function+builtin map] [punctuation (][operator *][number 2][punctuation )] [punctuation [][number 3][operator ..][number 5][punctuation ]]
      #|10|  [function+builtin putStrLn] [string "hello][escape \n\]
      #|11|  [escape \][string world"] [operator >>] [function+builtin print] [string 'c']
      #|12|  [meta M.][variable foo] [variable x'] [operator `elem`] [variable ys]
      #|13|[keyword data] [type+declaration Shape] [operator =] [type Circle] [type+builtin Double] [operator |] [type Square] [punctuation {] [variable side] [operator ::] [type+builtin Double] [punctuation }]
      #|14|[variable+declaration f] [punctuation (][string '][escape \'][string '][punctuation ,] [variable y][punctuation )] [operator =] [variable y] [operator `div`] [number 2] [operator -->] [number 3]
      #|
    ),
  )
}

///|
test "type and data instances declare their type" {
  assert_true(
    show("type instance F Int = Bool").contains("[type+declaration F]"),
  )
  assert_true(show("data instance D Int = D").contains("[type+declaration D]"))
  assert_true(show("type family F a").contains("[type+declaration F]"))
}
