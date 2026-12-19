///|
fn show(source : String) -> String {
  @syntax.render(source, @haxe.mode().tokenizer().tokenize(source)[:])
}

///|
fn show_hxml(source : String) -> String {
  @syntax.render(source, @haxe.hxml_mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|package foo.bar;
        #|import haxe.ds.StringMap;
        #|#if (js && !debug) @:keep #end
        #|/** Doc */
        #|@:meta(a, b) class Main<T> extends Base implements IFoo {
        #|  public var y(default, never):Float = -1.5e3;
        #|  static inline var X:Map<String, Array<Int>> = 0x1F;
        #|  public static function main<A>(q:String, ?z:Int = 1):Void {
        #|    var a = [1, 2, 3], b = {x: 1, y: 'two $a ${b.x + 1}$$'};
        #|    for (i in 0...10) trace("i=\n" + this.f(i));
        #|    switch (a.length) { case 1, Some(v): return; default: }
        #|    try { foo(); } catch (e:Dynamic) { super.g(); }
        #|    var r = ~/ab\/+c/gi;
        #|    cast(a, Array<Int>);
        #|  }
        #|}
        #|enum abstract Color(Int) from Int to Int { var Red = 1; }
        #|typedef T = { a:Int, b:String };
      ),
    ),
    content=(
      #|1|[keyword package] [variable foo][punctuation .][variable bar][punctuation ;]
      #|2|[keyword import] [variable haxe][punctuation .][variable ds][punctuation .][type StringMap][punctuation ;]
      #|3|[meta #if (js && !debug)] [meta @:keep] [meta #end]
      #|4|[comment+doc /** Doc */]
      #|5|[meta @:meta][punctuation (][variable a][punctuation ,] [variable b][punctuation )] [keyword class] [type+declaration Main][punctuation <][type T][punctuation >] [keyword extends] [type Base] [keyword implements] [type IFoo] [punctuation {]
      #|6|  [keyword public] [keyword var] [variable+declaration y][punctuation (][keyword default][punctuation ,] [keyword never][punctuation ):][type+builtin Float] [operator =] [operator -][number 1.5e3][punctuation ;]
      #|7|  [keyword static] [keyword inline] [keyword var] [variable+declaration X][punctuation :][type+builtin Map][punctuation <][type+builtin String][punctuation ,] [type+builtin Array][punctuation <][type+builtin Int][punctuation >>] [operator =] [number 0x1F][punctuation ;]
      #|8|  [keyword public] [keyword static] [keyword function] [function+declaration main][punctuation <][type A][punctuation >(][variable+declaration q][punctuation :][type+builtin String][punctuation ,] [operator ?][variable+declaration z][punctuation :][type+builtin Int] [operator =] [number 1][punctuation ):][type+builtin Void] [punctuation {]
      #|9|    [keyword var] [variable+declaration a] [operator =] [punctuation [][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation ],] [variable+declaration b] [operator =] [punctuation {][property x][punctuation :] [number 1][punctuation ,] [property y][punctuation :] [string 'two ][escape $][variable a][string  ][escape ${][variable b][punctuation .][property x] [operator +] [number 1][escape }$$][string '][punctuation };]
      #|10|    [keyword for] [punctuation (][variable+declaration i] [keyword in] [number 0][operator ...][number 10][punctuation )] [function+builtin trace][punctuation (][string "i=][escape \n][string "] [operator +] [variable+builtin this][punctuation .][function f][punctuation (][variable i][punctuation ));]
      #|11|    [keyword switch] [punctuation (][variable a][punctuation .][property length][punctuation )] [punctuation {] [keyword case] [number 1][punctuation ,] [type Some][punctuation (][variable v][punctuation ):] [keyword return][punctuation ;] [keyword default][punctuation :] [punctuation }]
      #|12|    [keyword try] [punctuation {] [function foo][punctuation ();] [punctuation }] [keyword catch] [punctuation (][variable+declaration e][punctuation :][type+builtin Dynamic][punctuation )] [punctuation {] [variable+builtin super][punctuation .][function g][punctuation ();] [punctuation }]
      #|13|    [keyword var] [variable+declaration r] [operator =] [regexp ~/ab\/+c/gi][punctuation ;]
      #|14|    [keyword cast][punctuation (][variable a][punctuation ,] [type+builtin Array][punctuation <][type+builtin Int][punctuation >);]
      #|15|  [punctuation }]
      #|16|[punctuation }]
      #|17|[keyword enum] [keyword abstract] [type+declaration Color][punctuation (][type+builtin Int][punctuation )] [keyword from] [type+builtin Int] [keyword to] [type+builtin Int] [punctuation {] [keyword var] [variable+declaration Red] [operator =] [number 1][punctuation ;] [punctuation }]
      #|18|[keyword typedef] [type+declaration T] [operator =] [punctuation {] [property a][punctuation :][type+builtin Int][punctuation ,] [property b][punctuation :][type+builtin String] [punctuation };]
      #|
    ),
  )
}

///|
test "multi-line comments, strings and interpolation" {
  inspect(
    show(
      (
        #|/* block
        #|   comment */ var s = "one
        #|two\t";
        #|var t = 'a ${ {
        #|  x: '${ y /* c
        #|  */ }'
        #|} } b
        #|c';
      ),
    ),
    content=(
      #|1|[comment /* block]
      #|2|[comment    comment */] [keyword var] [variable+declaration s] [operator =] [string "one]
      #|3|[string two][escape \t][string "][punctuation ;]
      #|4|[keyword var] [variable+declaration t] [operator =] [string 'a ][escape ${] [punctuation {]
      #|5|  [property x][punctuation :] [string '][escape ${] [variable y] [comment /* c]
      #|6|[comment   */] [escape }][string ']
      #|7|[punctuation }] [escape }][string  b]
      #|8|[string c'][punctuation ;]
      #|
    ),
  )
}

///|
test "hxml" {
  inspect(
    show_hxml(
      (
        #|# build file
        #|-cp src
        #|-main pkg.Main
        #|--next
        #|-D debug=1
        #|-js 'out file.js'
        #|--macro include('pkg')
        #|-lib 'unterminated
      ),
    ),
    content=(
      #|1|[comment # build file]
      #|2|[attribute -cp] src
      #|3|[attribute -main] [variable pkg][punctuation .][type Main]
      #|4|[attribute --next]
      #|5|[attribute -D] [variable+declaration debug][operator =]1
      #|6|[attribute -js] [string 'out file.js']
      #|7|[attribute --macro] [function include][punctuation (][string 'pkg'][punctuation )]
      #|8|[attribute -lib] [string 'unterminated]
      #|
    ),
  )
}
