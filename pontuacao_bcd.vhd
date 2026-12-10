--------------------------------------------------------------------------------
-- pontuacao_bcd.vhd
-- Contador BCD de 3 digitos (000 a 999), satura em 999.
--   zera : volta a 000          inc : soma 1 (pulso de 1 clock)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pontuacao_bcd is
    port (
        clk : in  std_logic;
        rst : in  std_logic;
        zera : in std_logic;
        inc : in  std_logic;
        d2, d1, d0 : out std_logic_vector(3 downto 0)   -- centena, dezena, unidade (BCD)
    );
end entity;

architecture rtl of pontuacao_bcd is
    signal c, d, u : unsigned(3 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or zera = '1' then
                c <= (others => '0');
                d <= (others => '0');
                u <= (others => '0');
            elsif inc = '1' and not (c = 9 and d = 9 and u = 9) then
                if u = 9 then
                    u <= (others => '0');
                    if d = 9 then
                        d <= (others => '0');
                        c <= c + 1;
                    else
                        d <= d + 1;
                    end if;
                else
                    u <= u + 1;
                end if;
            end if;
        end if;
    end process;
    d2 <= std_logic_vector(c);
    d1 <= std_logic_vector(d);
    d0 <= std_logic_vector(u);
end architecture;
