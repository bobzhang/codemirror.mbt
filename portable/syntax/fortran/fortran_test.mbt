///|
fn show(source : String) -> String {
  @syntax.render(source, @fortran.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|! comment
        #|#include "defs.h"
        #|module shapes
        #|  type, extends(base) :: point
        #|    real(kind=8) :: x = 1.5d0, y(3)
        #|  end type point
        #|contains
        #|  real function area(p) result(r)
        #|    type(point), intent(in) :: p
        #|    integer i, j
        #|    character(len=*), parameter :: msg = 'it''s', &
        #|      other = "two"
        #|    if (p%x .eq. 0 .and. i >= 1.and.j) then
        #|      call sqrt(p%x); r = abs(1.0e-3_dp) + B'0101'
        #|    end if
        #|    print *, 'split &
        #|      &string', .true.
        #|  end function area
        #|end module shapes
      ),
    ),
    content=(
      #|1|[comment ! comment]
      #|2|[meta #include "defs.h"]
      #|3|[keyword module] [variable+declaration shapes]
      #|4|  [keyword type][punctuation ,] [keyword extends][punctuation (][variable base][punctuation )] [punctuation ::] [type+declaration point]
      #|5|    [type+builtin real][punctuation (][variable kind][operator =][number 8][punctuation )] [punctuation ::] [variable+declaration x] [operator =] [number 1.5d0][punctuation ,] [variable+declaration y][punctuation (][number 3][punctuation )]
      #|6|  [keyword end] [keyword type] [type point]
      #|7|[keyword contains]
      #|8|  [type+builtin real] [keyword function] [function+declaration area][punctuation (][variable p][punctuation )] [keyword result][punctuation (][variable r][punctuation )]
      #|9|    [type+builtin type][punctuation (][type point][punctuation ),] [keyword intent][punctuation (][variable in][punctuation )] [punctuation ::] [variable+declaration p]
      #|10|    [type+builtin integer] [variable+declaration i][punctuation ,] [variable+declaration j]
      #|11|    [type+builtin character][punctuation (][variable len][operator =*][punctuation ),] [keyword parameter] [punctuation ::] [variable+declaration msg] [operator =] [string 'it][escape ''][string s'][punctuation ,] [punctuation &]
      #|12|      [variable+declaration other] [operator =] [string "two"]
      #|13|    [keyword if] [punctuation (][variable p][punctuation %][property x] [operator .eq.] [number 0] [operator .and.] [variable i] [operator >=] [number 1][operator .and.][variable j][punctuation )] [keyword then]
      #|14|      [keyword call] [function+builtin sqrt][punctuation (][variable p][punctuation %][property x][punctuation );] [variable r] [operator =] [function+builtin abs][punctuation (][number 1.0e-3_dp][punctuation )] [operator +] [number B'0101']
      #|15|    [keyword end] [keyword if]
      #|16|    [keyword print] [operator *][punctuation ,] [string 'split &]
      #|17|      [punctuation &][string string'][punctuation ,] [keyword .true.]
      #|18|  [keyword end] [keyword function] [function area]
      #|19|[keyword end] [keyword module] [variable shapes]
      #|
    ),
  )
}

///|
test "review: ! inside a string is text, and a comment after & is a comment" {
  inspect(
    show(
      (
        #|print *, 'Hello! &
        #|  &world'
        #|s = 'oops & ! text
        #|x = 1
        #|integer :: a, & ! continue
        #|  b
      ),
    ),
    content=(
      #|1|[keyword print] [operator *][punctuation ,] [string 'Hello! &]
      #|2|  [punctuation &][string world']
      #|3|[variable s] [operator =] [string 'oops & ! text]
      #|4|[variable x] [operator =] [number 1]
      #|5|[type+builtin integer] [punctuation ::] [variable+declaration a][punctuation ,] [punctuation &] [comment ! continue]
      #|6|  [variable+declaration b]
      #|
    ),
  )
}
