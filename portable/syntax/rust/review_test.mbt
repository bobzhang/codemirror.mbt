///|
test "review: short escapes do not swallow the closing quote" {
  inspect(
    show(
      (
        #|let s = "\x0";
        #|let t = "\u{1F";
        #|let u = 1;
      ),
    ),
    content=(
      #|1|[keyword let] [variable+declaration s] [operator =] [string "][escape \x0][string "][punctuation ;]
      #|2|[keyword let] [variable+declaration t] [operator =] [string "][escape \u{1F][string "][punctuation ;]
      #|3|[keyword let] [variable+declaration u] [operator =] [number 1][punctuation ;]
      #|
    ),
  )
}

///|
test "review: const generics and generic fn brackets" {
  inspect(
    show(
      (
        #|struct Buf<const N: usize, T>(T);
        #|impl<const N: usize> Buf<N> {}
        #|fn id<T>(x: T) -> T { x }
      ),
    ),
    content=(
      #|1|[keyword struct] [type+declaration Buf][punctuation <][keyword const] [variable+declaration+readonly N][punctuation :] [type+builtin usize][punctuation ,] [type T][punctuation >(][type T][punctuation );]
      #|2|[keyword impl][punctuation <][keyword const] [variable+declaration+readonly N][punctuation :] [type+builtin usize][punctuation >] [type Buf][punctuation <][type N][punctuation >] [punctuation {}]
      #|3|[keyword fn] [function+declaration id][punctuation <][type T][punctuation >(][variable x][punctuation :] [type T][punctuation )] [operator ->] [type T] [punctuation {] [variable x] [punctuation }]
      #|
    ),
  )
}
