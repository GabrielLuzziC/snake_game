--------------------------------------------------------------------------------
-- indicadores.vhd  (combinacional)
-- LEDs e displays auxiliares, usados para depuracao na placa.
--
--   LEDR(6:0) : botoes A, B, C, D, E, F, K do shield (acende enquanto apertado)
--   LEDR(7)   : estado INICIO
--   LEDR(8)   : estado GAME_OVER
--   LEDR(9)   : PLL travada
--   HEX5      : direcao atual da cobra: u (cima), r (direita), d (baixo), L (esquerda)
--   HEX4,HEX3 : apagados
-- Displays de 7 segmentos ativos em '0': (7)=ponto, (6..0)=g f e d c b a.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.snake_pkg.all;

entity indicadores is
    port (
        botoes     : in  std_logic_vector(6 downto 0);   -- nivel filtrado dos botoes
        estado     : in  std_logic_vector(1 downto 0);
        pll_locked : in  std_logic;
        dir        : in  std_logic_vector(1 downto 0);   -- direcao atual
        ledr       : out std_logic_vector(9 downto 0);
        hex5       : out std_logic_vector(7 downto 0);
        hex4       : out std_logic_vector(7 downto 0);
        hex3       : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of indicadores is
begin
    ledr(6 downto 0) <= botoes;
    ledr(7) <= '1' when estado = EST_INICIO    else '0';
    ledr(8) <= '1' when estado = EST_GAME_OVER else '0';
    ledr(9) <= pll_locked;

    with dir select hex5 <=
        "11100011" when DIR_CIMA,      -- u
        "10101111" when DIR_DIREITA,   -- r
        "10100001" when DIR_BAIXO,     -- d
        "11000111" when others;        -- L

    hex4 <= (others => '1');
    hex3 <= (others => '1');
end architecture;
