--------------------------------------------------------------------------------
-- reset_sync.vhd
-- Gerador do reset do sistema.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity reset_sync is
    port (
        clk         : in  std_logic;   -- clk_pix
        pll_locked  : in  std_logic;
        key_reset_n : in  std_logic;   -- KEY0, ativo em '0'
        rst         : out std_logic    -- ativo em '1'; liga na hora, desliga sincronizado
    );
end entity;

architecture rtl of reset_sync is
    signal r : std_logic_vector(1 downto 0) := (others => '1');
begin
    process (clk, pll_locked, key_reset_n)
    begin
        if pll_locked = '0' or key_reset_n = '0' then
            r <= (others => '1');
        elsif rising_edge(clk) then
            r <= r(0) & '0';
        end if;
    end process;

    rst <= r(1);
end architecture;
