--------------------------------------------------------------------------------
-- lfsr.vhd
-- LFSR de 16 bits (Fibonacci), polinomio x^16 + x^14 + x^13 + x^11 + 1
-- (periodo maximo: 65535 estados, todos exceto o zero).
-- Roda livre a cada clock: o valor usado para sortear a comida depende do
-- instante em que o jogador age, o que torna a sequencia imprevisivel.
-- Protecao: se cair no estado nulo (que trava um LFSR), recarrega a semente.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity lfsr is
    port (
        clk : in  std_logic;
        rst : in  std_logic;
        q   : out std_logic_vector(15 downto 0)
    );
end entity;

architecture rtl of lfsr is
    constant SEMENTE : std_logic_vector(15 downto 0) := x"ACE1";
    signal r : std_logic_vector(15 downto 0) := SEMENTE;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or r = x"0000" then
                r <= SEMENTE;
            else
                r <= r(14 downto 0) & (r(15) xor r(13) xor r(12) xor r(10));
            end if;
        end if;
    end process;
    q <= r;
end architecture;
