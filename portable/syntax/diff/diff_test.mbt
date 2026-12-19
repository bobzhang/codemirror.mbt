///|
fn show(source : String) -> String {
  @syntax.render(source, @diff.mode().tokenizer().tokenize(source)[:])
}

///|
test "headers, hunks and changed lines" {
  inspect(
    show(
      (
        #|diff --git a/q.sql b/q.sql
        #|index 83db48f..bf269f4 100644
        #|--- a/q.sql
        #|+++ b/q.sql
        #|@@ -1,3 +1,3 @@ select
        #| SELECT 1;
        #|--- a comment
        #|+++ counter
        #|
        #|\ No newline at end of file
        #|diff --git a/x b/x
        #|--- a/x
        #|+++ b/x
      ),
    ),
    content=(
      #|1|[meta diff --git a/q.sql b/q.sql]
      #|2|index 83db48f..bf269f4 100644
      #|3|[meta --- a/q.sql]
      #|4|[meta +++ b/q.sql]
      #|5|[meta @@ -1,3 +1,3 @@ select]
      #|6| SELECT 1;
      #|7|[deleted --- a comment]
      #|8|[inserted +++ counter]
      #|9|
      #|10|[comment \ No newline at end of file]
      #|11|[meta diff --git a/x b/x]
      #|12|[meta --- a/x]
      #|13|[meta +++ b/x]
      #|
    ),
  )
}
