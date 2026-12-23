///|
fn tokens(text : String) -> String {
  let state = @rocq.State::new()
  text
  .split("\n")
  .map(line => {
    let source = line.to_owned()
    state
    .tokenize_line(source, tab_size=4)
    .map(span => {
      let body = source[span.start:span.end].to_owned()
      match span.style {
        Some(style) => "[\{style} \{body}]"
        None => body
      }
    })
    .join("")
  })
  .join("\n")
}

///|
test "commands, terms and tactics" {
  inspect(
    tokens(
      (
        #|From Corelib Require Import ssreflect Init.Nat.
        #|Local Open Scope nat_scope.
        #|Set Printing All.
        #|Fixpoint double (n : nat) : nat :=
        #|  match n with
        #|  | 0 => 0
        #|  | S n' => S (S (double n'))
        #|  end.
        #|Theorem double_ok : forall n, double n = Nat.add n n.
        #|Proof with auto.
        #|  intros n. induction n as [| n IH]; simpl.
        #|  - (* left *) exact (left n).
        #|  -- rewrite <- IH at 1 by lia; try left...
        #|  2: { all: now apply @foo. }
        #|Qed.
        #|Definition f (A : Type) (x : A) : Prop := x = x.(p)%nat.
      ),
    ),
    content=(
      #|[keyword From] [variable Corelib] [keyword Require] [keyword Import] [variable ssreflect] [qualifier Init.][variable Nat][punctuation .]
      #|[keyword Local] [keyword Open] [keyword Scope] [variable nat_scope][punctuation .]
      #|[keyword Set] [keyword Printing] [keyword All][punctuation .]
      #|[keyword Fixpoint] [def double] ([variable n] [operator :] [variable nat]) [operator :] [variable nat] [operator :=]
      #|  [keyword match] [variable n] [keyword with]
      #|  [operator |] [number 0] [operator =>] [number 0]
      #|  [operator |] [variable S] [variable n'] [operator =>] [variable S] ([variable S] ([variable double] [variable n']))
      #|  [keyword end][punctuation .]
      #|[keyword Theorem] [def double_ok] [operator :] [keyword forall] [variable n], [variable double] [variable n] [operator =] [qualifier Nat.][variable add] [variable n] [variable n][punctuation .]
      #|[keyword Proof] [keyword with] [variable auto][punctuation .]
      #|  [builtin intros] [variable n][punctuation .] [builtin induction] [variable n] [keyword as] [[operator |] [variable n] [variable IH]]; [builtin simpl][punctuation .]
      #|  [keyword -] [comment (* left *)] [builtin exact] ([variable left] [variable n])[punctuation .]
      #|  [keyword --] [builtin rewrite] [operator <-] [variable IH] [keyword at] [number 1] [keyword by] [builtin lia]; [builtin try] [builtin left][punctuation ...]
      #|  [attribute 2:] [bracket {] [attribute all:] [builtin now] [builtin apply] [operator @][variable foo][punctuation .] [bracket }]
      #|[keyword Qed][punctuation .]
      #|[keyword Definition] [def f] ([variable A] [operator :] [type Type]) ([variable x] [operator :] [variable A]) [operator :] [type Prop] [operator :=] [variable x] [operator =] [variable x].([variable p])[qualifier %nat][punctuation .]
    ),
  )
}

///|
test "declared names" {
  inspect(
    tokens(
      (
        #|Variables (A B : Type) (x : A).
        #|Axioms p q : Prop.
        #|Module Type M. End M.
        #|Canonical Structure s := t.
        #|Let Fixpoint g n := n.
        #|Inductive even : nat -> Prop := O_even : even 0
        #|with odd : nat -> Prop := .
        #|Instance : Foo. Declare Scope s.
        #|#[local, deprecated(since="8.1")] Program Definition x := 1.
        #|Notation "x + y" := (plus x y) (at level 50, left associativity).
        #|Hint Extern 1 => left : core.
        #|Ltac2 rec go x := match! goal with | [ |- _ ] => split > [left | right] end.
        #|Ltac t H := lazymatch goal with | |- _ => first [apply H | constructor] end.
        #|Print Field. Check Field.
      ),
    ),
    content=(
      #|[keyword Variables] ([def A] [def B] [operator :] [type Type]) ([def x] [operator :] [variable A])[punctuation .]
      #|[keyword Axioms] [def p] [def q] [operator :] [type Prop][punctuation .]
      #|[keyword Module] [keyword Type] [def M][punctuation .] [keyword End] [variable M][punctuation .]
      #|[keyword Canonical] [keyword Structure] [def s] [operator :=] [variable t][punctuation .]
      #|[keyword Let] [keyword Fixpoint] [def g] [variable n] [operator :=] [variable n][punctuation .]
      #|[keyword Inductive] [def even] [operator :] [variable nat] [operator ->] [type Prop] [operator :=] [variable O_even] [operator :] [variable even] [number 0]
      #|[keyword with] [def odd] [operator :] [variable nat] [operator ->] [type Prop] [operator :=] [punctuation .]
      #|[keyword Instance] [operator :] [variable Foo][punctuation .] [keyword Declare] [keyword Scope] [variable s][punctuation .]
      #|[meta #[][meta local, deprecated][meta (since=][string "8.1"][meta )][meta ]] [keyword Program] [keyword Definition] [def x] [operator :=] [number 1][punctuation .]
      #|[keyword Notation] [string "x + y"] [operator :=] ([variable plus] [variable x] [variable y]) ([keyword at] [keyword level] [number 50], [variable left] [keyword associativity])[punctuation .]
      #|[keyword Hint] [keyword Extern] [number 1] [operator =>] [builtin left] [operator :] [variable core][punctuation .]
      #|[keyword Ltac2] [keyword rec] [def go] [variable x] [operator :=] [keyword match][operator !] [variable goal] [keyword with] [operator |] [ [operator |-] [variable _] ] [operator =>] [builtin split] [operator >] [[builtin left] [operator |] [builtin right]] [keyword end][punctuation .]
      #|[keyword Ltac] [def t] [variable H] [operator :=] [keyword lazymatch] [variable goal] [keyword with] [operator |] [operator |-] [variable _] [operator =>] [builtin first] [[builtin apply] [variable H] [operator |] [builtin constructor]] [keyword end][punctuation .]
      #|[keyword Print] [keyword Field][punctuation .] [keyword Check] [variable Field][punctuation .]
    ),
  )
}

///|
test "comments, strings and numbers" {
  inspect(
    tokens(
      (
        #|(* a (* b *) "*)" c
        #|  "open
        #|  *)" *) Check "a""b *)
        #|c". Check 1.5e-3 + 0xF.8p2 + 1_000. Check 1.
        #|Notation "{ x , .. , y }" := (cons x .. (cons y nil) ..).
      ),
    ),
    content=(
      #|[comment (* a (* b *) "*)" c]
      #|[comment   "open]
      #|[comment   *)" *)] [keyword Check] [string "a""b *)]
      #|[string c"][punctuation .] [keyword Check] [number 1.5e-3] [operator +] [number 0xF.8p2] [operator +] [number 1_000][punctuation .] [keyword Check] [number 1][punctuation .]
      #|[keyword Notation] [string "{ x , .. , y }"] [operator :=] ([variable cons] [variable x] [operator ..] ([variable cons] [variable y] [variable nil]) [operator ..])[punctuation .]
    ),
  )
}

///|
test "Unicode identifiers and symbols" {
  inspect(
    tokens(
      (
        #|Lemma α₁_ok' : ∀ (ℕ𝔸 : Set), α₁ → λx ⊕ β.γ ≤? 変数.
        #|Notation "⟨ x , y ⟩" := {| px := x; py := y |}. Compute ⟨1, 2⟩ 😀 a.
      ),
    ),
    content=(
      #|[keyword Lemma] [def α₁_ok'] [operator :] [keyword ∀] ([variable ℕ𝔸] [operator :] [type Set]), [variable α₁] [operator →] [variable λx] [operator ⊕] [qualifier β.][variable γ] [operator ≤][operator ?] [variable 変数][punctuation .]
      #|[keyword Notation] [string "⟨ x , y ⟩"] [operator :=] {[operator |] [variable px] [operator :=] [variable x]; [variable py] [operator :=] [variable y] [operator |]}[punctuation .] [keyword Compute] [operator ⟨][number 1], [number 2][operator ⟩] [operator 😀] [variable a][punctuation .]
    ),
  )
}

///|
test "ssreflect" {
  inspect(
    tokens(
      (
        #|Lemma addn0 n : n + 0 = n.
        #|Proof. by elim: n => [|n IHn] //=; rw IHn. Qed.
        #|Proof. move=> p /(_ p) q; exact: q. Qed.
        #|have h : forall m, m = left by exact: addn0.
      ),
    ),
    content=(
      #|[keyword Lemma] [def addn0] [variable n] [operator :] [variable n] [operator +] [number 0] [operator =] [variable n][punctuation .]
      #|[keyword Proof][punctuation .] [keyword by] [builtin elim][operator :] [variable n] [operator =>] [[operator |][variable n] [variable IHn]] [operator //=]; [builtin rw] [variable IHn][punctuation .] [keyword Qed][punctuation .]
      #|[keyword Proof][punctuation .] [builtin move][operator =>] [variable p] [operator /]([variable _] [variable p]) [variable q]; [builtin exact][operator :] [variable q][punctuation .] [keyword Qed][punctuation .]
      #|[builtin have] [variable h] [operator :] [keyword forall] [variable m], [variable m] [operator =] [variable left] [keyword by] [builtin exact][operator :] [variable addn0][punctuation .]
    ),
  )
}

///|
/// Each line re-indented from the state that the lines before it leave.
fn reindent(text : String) -> String {
  let state = @rocq.State::new()
  text
  .split("\n")
  .map(line => {
    let body = line.trim().to_owned()
    let line = " ".repeat(state.indent(body).unwrap_or(-1).max(0)) + body
    ignore(state.tokenize_line(line, tab_size=4))
    line
  })
  .join("\n")
}

///|
test "indentation of commands and proofs" {
  let source =
    #|Inductive tree : Type :=
    #|  | Leaf : tree
    #|  | Node (l r : tree).
    #|Fixpoint size (t : tree) : nat :=
    #|  match t with
    #|  | Leaf => 0
    #|  | Node l r =>
    #|      if test l then f (
    #|        l
    #|      )
    #|  end.
    #|Lemma foo :
    #|  forall n, n = n.
    #|Proof.
    #|  induction n; simpl.
    #|  - reflexivity.
    #|  - destruct n.
    #|    + easy.
    #|    + rewrite a,
    #|        b.
    #|      split.
    #|      {
    #|        easy.
    #|      }
    #|      easy.
    #|  - easy.
    #|Qed.
    #|Check 1.
  assert_eq(reindent(source), source)
}

///|
test "a proof keeps the indentation it already has" {
  let state = @rocq.State::new()
  for line in ["Lemma foo : True.", "Proof.", "have h : True.", "by [].", ""] {
    ignore(state.tokenize_line(line))
  }
  inspect(state.indent("").unwrap(), content="0")
  let state = @rocq.State::new()
  for line in ["Goal True.", "    split; ["] {
    ignore(state.tokenize_line(line))
  }
  inspect(state.indent("").unwrap(), content="6")
  inspect(state.indent("]").unwrap(), content="4")
  ignore(state.tokenize_line("(* comment"))
  assert_eq(state.indent(""), None)
}

///|
test "a copied state is independent" {
  let state = @rocq.State::new()
  ignore(state.tokenize_line("Goal True. - match x with | ("))
  let copy = state.copy()
  ignore(state.tokenize_line(") end. + x."))
  assert_eq(copy.indent(")"), Some(2))
  ignore(copy.tokenize_line(") end."))
  assert_eq(copy.indent("+"), Some(2))
}
