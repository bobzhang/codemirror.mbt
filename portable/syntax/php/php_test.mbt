///|
fn show(source : String) -> String {
  @syntax.render(source, @php.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|<ul><?php foreach ($items as $i): ?><li><?= $i ?></li><?php endforeach; ?></ul>
        #|<?php
        #|namespace App\Http; use Foo\Bar, Baz;
        #|/**
        #| * Doc. */
        #|#[Route('/x')]
        #|final class Item extends Base implements \JsonSerializable {
        #|    const MAX = 10; // ends here ?> not php
        #|<?php
        #|    public function get(?int $n): static|null {
        #|        $s = "a {$this->map['k']} $n->name \"q\"
        #|b";
        #|        return self::MAX + strlen(<<<EOT
        #|          Body $s {$n}
        #|          EOT) . Item::make()->value;
        #|    }
        #|}
      ),
    ),
    content=(
      #|1|<ul>[meta <?php] [keyword foreach] [punctuation (][variable $items] [keyword as] [variable $i][punctuation )][operator :] [meta ?>]<li>[meta <?=] [variable $i] [meta ?>]</li>[meta <?php] [keyword endforeach][punctuation ;] [meta ?>]</ul>
      #|2|[meta <?php]
      #|3|[keyword namespace] [type App\Http][punctuation ;] [keyword use] [type Foo\Bar][punctuation ,] [type Baz][punctuation ;]
      #|4|[comment+doc /**]
      #|5|[comment+doc  * Doc. */]
      #|6|[meta #[Route('/x')]]
      #|7|[keyword final] [keyword class] [type+declaration Item] [keyword extends] [type Base] [keyword implements] [type \JsonSerializable] [punctuation {]
      #|8|    [keyword const] [variable+declaration+readonly MAX] [operator =] [number 10][punctuation ;] [comment // ends here ][meta ?>] not php
      #|9|[meta <?php]
      #|10|    [keyword public] [keyword function] [function+declaration get][punctuation (][operator ?][type+builtin int] [variable $n][punctuation )][operator :] [keyword static][operator |][keyword null] [punctuation {]
      #|11|        [variable $s] [operator =] [string "a ][escape {][variable+builtin $this][operator ->][property map][punctuation [][string 'k'][punctuation ]][escape }][string  ][variable $n][operator ->][property name][string  ][escape \"][string q][escape \"]
      #|12|[string b"][punctuation ;]
      #|13|        [keyword return] [type+builtin self][punctuation ::][variable+readonly MAX] [operator +] [function+builtin strlen][punctuation (][string <<<EOT]
      #|14|[string           Body ][variable $s][string  ][escape {][variable $n][escape }]
      #|15|          [string EOT][punctuation )] [operator .] [type Item][punctuation ::][function make][punctuation ()][operator ->][property value][punctuation ;]
      #|16|    [punctuation }]
      #|17|[punctuation }]
      #|
    ),
  )
}
