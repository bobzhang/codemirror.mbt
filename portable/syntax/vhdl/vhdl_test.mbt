///|
fn show(source : String) -> String {
  @syntax.render(source, @vhdl.mode().tokenizer().tokenize(source)[:])
}

///|
test "golden sample" {
  inspect(
    show(
      (
        #|-- comment
        #|library IEEE;
        #|use IEEE.std_logic_1164.all;
        #|entity foo is
        #|  port (a : in std_logic; b : out bit);
        #|end foo;
        #|architecture rtl of foo is
        #|begin
        #|  b <= '1' when a = "0101" else '0';
        #|  `meta $x
        #|end rtl;
      ),
    ),
    content=(
      #|1|[comment -- comment]
      #|2|[keyword library] [variable IEEE][punctuation ;]
      #|3|[keyword use] [variable IEEE][punctuation .][property std_logic_1164][punctuation .][keyword all][punctuation ;]
      #|4|[keyword entity] [type+declaration foo] [keyword is]
      #|5|  [keyword port] [punctuation (][variable+declaration a] [punctuation :] [keyword in] [type+builtin std_logic][punctuation ;] [variable+declaration b] [punctuation :] [keyword out] [type+builtin bit][punctuation );]
      #|6|[keyword end] [variable foo][punctuation ;]
      #|7|[keyword architecture] [type+declaration rtl] [keyword of] [type foo] [keyword is]
      #|8|[keyword begin]
      #|9|  [variable b] [operator <=] [string '1'] [keyword when] [variable a] [operator =] [string "0101"] [keyword else] [string '0'][punctuation ;]
      #|10|  [meta `meta $x]
      #|11|[keyword end] [variable rtl][punctuation ;]
      #|
    ),
  )
}

///|
test "vhdl constructs" {
  inspect(
    show(
      (
        #|--! Doc comment
        #|LIBRARY ieee; USE ieee.numeric_std.ALL;
        #|ENTITY Counter IS
        #|  GENERIC (WIDTH : natural := 8; INIT, STEP : integer := 0);
        #|  PORT (
        #|    clk, rst : IN  std_logic;
        #|    q        : OUT unsigned(WIDTH - 1 DOWNTO 0);
        #|    \bus name\ : inout my_bus_t
        #|  );
        #|END ENTITY Counter;
        #|architecture rtl of Counter is
        #|  type state_t is (IDLE, RUN);
        #|  subtype byte_t is std_logic_vector(7 downto 0);
        #|  type mem_t is array (0 to 255) of byte_t;
        #|  signal state, next_state : state_t := IDLE;
        #|  constant MAX : integer := 16#FF# + 2#1010_1010# + 1.5e3;
        #|  shared variable v : real := 1.0E-3;
        #|  attribute keep : boolean;
        #|  attribute keep of state : signal is true;
        #|  function inc(x : unsigned) return unsigned is
        #|  begin
        #|    return x + 1;
        #|  end function inc;
        #|  procedure p(signal s : out bit; constant c : in time) is begin end procedure;
        #|  component adder is port (a, b : in bit; s : out bit); end component;
        #|begin
        #|  process (clk) begin
        #|    if rising_edge(clk) and clk'event then
        #|      q <= to_unsigned(INIT, q'length) when rst = '1' else q + 1;
        #|      v := v ** 2; wait for 10 ns;
        #|      report "said ""hi""" severity note;
        #|      b <= X"FF" & B"1010" & 8UX"0F" & std_logic_vector'("01") & ''';
        #|    end if;
        #|  end process;
        #|  gen: for i in 0 to 3 generate
        #|    u1 : adder port map (a => q(i), b => '0', s => open);
        #|    u2 : entity work.adder(rtl) port map (a => q(i), b => '1', s => open);
        #|  end generate;
        #|  /* block
        #|     comment */ q <= (others => '0');
        #|end architecture rtl;
      ),
    ),
    content=(
      #|1|[comment+doc --! Doc comment]
      #|2|[keyword LIBRARY] [variable ieee][punctuation ;] [keyword USE] [variable ieee][punctuation .][property numeric_std][punctuation .][keyword ALL][punctuation ;]
      #|3|[keyword ENTITY] [type+declaration Counter] [keyword IS]
      #|4|  [keyword GENERIC] [punctuation (][variable+declaration WIDTH] [punctuation :] [type+builtin natural] [operator :=] [number 8][punctuation ;] [variable+declaration INIT][punctuation ,] [variable+declaration STEP] [punctuation :] [type+builtin integer] [operator :=] [number 0][punctuation );]
      #|5|  [keyword PORT] [punctuation (]
      #|6|    [variable+declaration clk][punctuation ,] [variable+declaration rst] [punctuation :] [keyword IN]  [type+builtin std_logic][punctuation ;]
      #|7|    [variable+declaration q]        [punctuation :] [keyword OUT] [type+builtin unsigned][punctuation (][variable WIDTH] [operator -] [number 1] [keyword DOWNTO] [number 0][punctuation );]
      #|8|    [variable+declaration \bus name\] [punctuation :] [keyword inout] [type my_bus_t]
      #|9|  [punctuation );]
      #|10|[keyword END] [keyword ENTITY] [variable Counter][punctuation ;]
      #|11|[keyword architecture] [type+declaration rtl] [keyword of] [type Counter] [keyword is]
      #|12|  [keyword type] [type+declaration state_t] [keyword is] [punctuation (][variable IDLE][punctuation ,] [variable RUN][punctuation );]
      #|13|  [keyword subtype] [type+declaration byte_t] [keyword is] [type+builtin std_logic_vector][punctuation (][number 7] [keyword downto] [number 0][punctuation );]
      #|14|  [keyword type] [type+declaration mem_t] [keyword is] [keyword array] [punctuation (][number 0] [keyword to] [number 255][punctuation )] [keyword of] [type byte_t][punctuation ;]
      #|15|  [keyword signal] [variable+declaration state][punctuation ,] [variable+declaration next_state] [punctuation :] [type state_t] [operator :=] [variable IDLE][punctuation ;]
      #|16|  [keyword constant] [variable+declaration+readonly MAX] [punctuation :] [type+builtin integer] [operator :=] [number 16#FF#] [operator +] [number 2#1010_1010#] [operator +] [number 1.5e3][punctuation ;]
      #|17|  [keyword shared] [keyword variable] [variable+declaration v] [punctuation :] [type+builtin real] [operator :=] [number 1.0E-3][punctuation ;]
      #|18|  [keyword attribute] [variable+declaration keep] [punctuation :] [type+builtin boolean][punctuation ;]
      #|19|  [keyword attribute] [variable keep] [keyword of] [variable state] [punctuation :] [keyword signal] [keyword is] [variable+builtin+readonly true][punctuation ;]
      #|20|  [keyword function] [function+declaration inc][punctuation (][variable+declaration x] [punctuation :] [type+builtin unsigned][punctuation )] [keyword return] [type+builtin unsigned] [keyword is]
      #|21|  [keyword begin]
      #|22|    [keyword return] [variable x] [operator +] [number 1][punctuation ;]
      #|23|  [keyword end] [keyword function] [variable inc][punctuation ;]
      #|24|  [keyword procedure] [function+declaration p][punctuation (][keyword signal] [variable+declaration s] [punctuation :] [keyword out] [type+builtin bit][punctuation ;] [keyword constant] [variable+declaration+readonly c] [punctuation :] [keyword in] [type+builtin time][punctuation )] [keyword is] [keyword begin] [keyword end] [keyword procedure][punctuation ;]
      #|25|  [keyword component] [type+declaration adder] [keyword is] [keyword port] [punctuation (][variable+declaration a][punctuation ,] [variable+declaration b] [punctuation :] [keyword in] [type+builtin bit][punctuation ;] [variable+declaration s] [punctuation :] [keyword out] [type+builtin bit][punctuation );] [keyword end] [keyword component][punctuation ;]
      #|26|[keyword begin]
      #|27|  [keyword process] [punctuation (][variable clk][punctuation )] [keyword begin]
      #|28|    [keyword if] [function+builtin rising_edge][punctuation (][variable clk][punctuation )] [operator and] [variable clk][operator '][property event] [keyword then]
      #|29|      [variable q] [operator <=] [function+builtin to_unsigned][punctuation (][variable INIT][punctuation ,] [variable q][operator '][property length][punctuation )] [keyword when] [variable rst] [operator =] [string '1'] [keyword else] [variable q] [operator +] [number 1][punctuation ;]
      #|30|      [variable v] [operator :=] [variable v] [operator **] [number 2][punctuation ;] [keyword wait] [keyword for] [number 10] [number ns][punctuation ;]
      #|31|      [keyword report] [string "said ][escape ""][string hi][escape ""][string "] [keyword severity] [variable+builtin+readonly note][punctuation ;]
      #|32|      [variable b] [operator <=] [number X"FF"] [operator &] [number B"1010"] [operator &] [number 8UX"0F"] [operator &] [type+builtin std_logic_vector][operator '][punctuation (][string "01"][punctuation )] [operator &] [string '''][punctuation ;]
      #|33|    [keyword end] [keyword if][punctuation ;]
      #|34|  [keyword end] [keyword process][punctuation ;]
      #|35|  [variable gen][punctuation :] [keyword for] [variable+declaration i] [keyword in] [number 0] [keyword to] [number 3] [keyword generate]
      #|36|    [variable u1] [punctuation :] [type adder] [keyword port] [keyword map] [punctuation (][variable a] [operator =>] [variable q][punctuation (][variable i][punctuation ),] [variable b] [operator =>] [string '0'][punctuation ,] [variable s] [operator =>] [keyword open][punctuation );]
      #|37|    [variable u2] [punctuation :] [keyword entity] [variable work][punctuation .][property adder][punctuation (][variable rtl][punctuation )] [keyword port] [keyword map] [punctuation (][variable a] [operator =>] [variable q][punctuation (][variable i][punctuation ),] [variable b] [operator =>] [string '1'][punctuation ,] [variable s] [operator =>] [keyword open][punctuation );]
      #|38|  [keyword end] [keyword generate][punctuation ;]
      #|39|  [comment /* block]
      #|40|[comment      comment */] [variable q] [operator <=] [punctuation (][keyword others] [operator =>] [string '0'][punctuation );]
      #|41|[keyword end] [keyword architecture] [variable rtl][punctuation ;]
      #|
    ),
  )
}

///|
test "multi-line comments and interface lists" {
  inspect(
    show(
      (
        #|entity e is
        #|  generic (
        #|    N : positive := 4 /* a block
        #|    comment, a : b */ ; M,
        #|    K : natural);
        #|  port ( clk : in bit;
        #|    d : in bit_vector(N - 1 downto 0);
        #|    q : out bit);
        #|end entity;
        #|architecture a of e is begin
        #|  lbl : q <= d(0);
        #|end;
      ),
    ),
    content=(
      #|1|[keyword entity] [type+declaration e] [keyword is]
      #|2|  [keyword generic] [punctuation (]
      #|3|    [variable+declaration N] [punctuation :] [type+builtin positive] [operator :=] [number 4] [comment /* a block]
      #|4|[comment     comment, a : b */] [punctuation ;] [variable+declaration M][punctuation ,]
      #|5|    [variable+declaration K] [punctuation :] [type+builtin natural][punctuation );]
      #|6|  [keyword port] [punctuation (] [variable+declaration clk] [punctuation :] [keyword in] [type+builtin bit][punctuation ;]
      #|7|    [variable+declaration d] [punctuation :] [keyword in] [type+builtin bit_vector][punctuation (][variable N] [operator -] [number 1] [keyword downto] [number 0][punctuation );]
      #|8|    [variable+declaration q] [punctuation :] [keyword out] [type+builtin bit][punctuation );]
      #|9|[keyword end] [keyword entity][punctuation ;]
      #|10|[keyword architecture] [type+declaration a] [keyword of] [type e] [keyword is] [keyword begin]
      #|11|  [variable lbl] [punctuation :] [variable q] [operator <=] [variable d][punctuation (][number 0][punctuation );]
      #|12|[keyword end][punctuation ;]
      #|
    ),
  )
}
