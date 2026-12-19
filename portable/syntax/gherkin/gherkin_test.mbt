///|
fn show(source : String) -> String {
  @syntax.render(source, @gherkin.mode().tokenizer().tokenize(source)[:])
}

///|
test "features, outlines and tables" {
  inspect(
    show(
      (
        #|# language: en
        #|@billing @slow # tags
        #|Feature: Refunds
        #|  Customers get their money back.
        #|
        #|  Rule: Only within 30 days
        #|  Scenario Outline: Refund <item>
        #|    Given a "paid" order for <item>
        #|    And the order is <days> days old
        #|    * the clerk says:
        #|      """markdown
        #|      Refund of <item> "approved"
        #|      ```
        #|      """
        #|    Then the table shows
        #|      | key | value \| pipe |
        #|
        #|    Examples: Recent
        #|      | item  | days |
        #|      | shoes | 3    |
        #|  Scenario: Plain <not a placeholder>
        #|    When I call "x"
      ),
    ),
    content=(
      #|1|[meta # language: en]
      #|2|[meta @billing] [meta @slow] [comment # tags]
      #|3|[keyword Feature:] [heading Refunds]
      #|4|  Customers get their money back.
      #|5|
      #|6|  [keyword Rule:] [heading Only within 30 days]
      #|7|  [keyword Scenario Outline:] [heading Refund ][variable <item>]
      #|8|    [keyword Given] a [string "paid"] order for [variable <item>]
      #|9|    [keyword And] the order is [variable <days>] days old
      #|10|    [keyword *] the clerk says:
      #|11|      [string """][meta markdown]
      #|12|      [string Refund of <item> "approved"]
      #|13|      [string ```]
      #|14|      [string """]
      #|15|    [keyword Then] the table shows
      #|16|      [punctuation |] [string key] [punctuation |] [string value ][escape \|][string  pipe] [punctuation |]
      #|17|
      #|18|    [keyword Examples:] [heading Recent]
      #|19|      [punctuation |] [heading item]  [punctuation |] [heading days] [punctuation |]
      #|20|      [punctuation |] [string shoes] [punctuation |] [string 3]    [punctuation |]
      #|21|  [keyword Scenario:] [heading Plain <not a placeholder>]
      #|22|    [keyword When] I call [string "x"]
      #|
    ),
  )
}

///|
test "other dialects" {
  inspect(
    show(
      (
        #|# language: fr
        #|Fonctionnalité: Paiement
        #|  Scénario: Réussi
        #|    Soit un client
        #|    Et un panier
      ),
    ),
    content=(
      #|1|[meta # language: fr]
      #|2|[keyword Fonctionnalité:] [heading Paiement]
      #|3|  [keyword Scénario:] [heading Réussi]
      #|4|    [keyword Soit] un client
      #|5|    [keyword Et] un panier
      #|
    ),
  )
}

///|
test "review: description lines that start like foreign steps" {
  inspect(
    show(
      (
        #|Feature: Refunds
        #|  As a customer
        #|  I want a refund
        #|  A user can cancel
        #|  Scenario: S
        #|    Given x
        #|    A step in Slovak
      ),
    ),
    content=(
      #|1|[keyword Feature:] [heading Refunds]
      #|2|  As a customer
      #|3|  I want a refund
      #|4|  A user can cancel
      #|5|  [keyword Scenario:] [heading S]
      #|6|    [keyword Given] x
      #|7|    [keyword A] step in Slovak
      #|
    ),
  )
}

///|
test "review: an unclosed < before a string" {
  inspect(
    show(
      (
        #|Scenario Outline: S
        #|  When price < 10 and status is "active"
      ),
    ),
    content=(
      #|1|[keyword Scenario Outline:] [heading S]
      #|2|  [keyword When] price < 10 and status is [string "active"]
      #|
    ),
  )
}
