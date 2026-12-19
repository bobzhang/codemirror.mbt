///|
fn show(source : String) -> String {
  @syntax.render(source, @python.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|@dataclass(frozen=True)
        #|class Point(Base):
        #|    """A point.
        #|    Spans lines."""
        #|    MAX: int = 0x1F
        #|    def norm(self, *, scale: float = 1.5e3) -> "float":
        #|        return math.hypot(self.x, self.y) * scale @ m
        #|s = f"{x!r:>{width}} {{lit}}\n" + rb'\d' + 'cont\
        #|inued'
        #|match point:
        #|    case Point(x=0): print(len(s), ...)
      ),
    ),
    content=(
      #|1|[meta @dataclass][punctuation (][variable frozen][operator =][keyword True][punctuation )]
      #|2|[keyword class] [type+declaration Point][punctuation (][type Base][punctuation ):]
      #|3|    [string """A point.]
      #|4|[string     Spans lines."""]
      #|5|    [variable+readonly MAX][punctuation :] [type+builtin int] [operator =] [number 0x1F]
      #|6|    [keyword def] [function+declaration norm][punctuation (][variable+builtin self][punctuation ,] [operator *][punctuation ,] [variable scale][punctuation :] [type+builtin float] [operator =] [number 1.5e3][punctuation )] [operator ->] [string "float"][punctuation :]
      #|7|        [keyword return] [variable math][punctuation .][function hypot][punctuation (][variable+builtin self][punctuation .][property x][punctuation ,] [variable+builtin self][punctuation .][property y][punctuation )] [operator *] [variable scale] [operator @] [variable m]
      #|8|[variable s] [operator =] [string f"][escape {][variable x][operator !][variable r][escape :][string >][escape {][variable width][escape }}][string  ][escape {{][string lit][escape }}\n][string "] [operator +] [string rb'\d'] [operator +] [string 'cont][escape \]
      #|9|[string inued']
      #|10|[keyword match] [variable point][punctuation :]
      #|11|    [keyword case] [type Point][punctuation (][variable x][operator =][number 0][punctuation ):] [function+builtin print][punctuation (][function+builtin len][punctuation (][variable s][punctuation ),] [operator ...][punctuation )]
      #|
    ),
  )
}
