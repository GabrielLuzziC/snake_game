--------------------------------------------------------------------------------
-- sincronizador_botoes.vhd
-- Bloco "Sincronizador" do diagrama: condiciona os 7 botoes do shield e o
-- KEY1 da placa.
--
-- Os botoes sao ativos em '0' e assincronos. Cada um passa pelo bloco
-- 'debounce' (sincronizador de 2 FF, filtro de 10 ms e deteccao de borda).
--
-- Botoes do shield (conector Arduino):
--   shield_n(0) = A = D2 = cima       shield_n(4) = E = D6
--   shield_n(1) = B = D3 = direita    shield_n(5) = F = D7
--   shield_n(2) = C = D4 = baixo      shield_n(6) = K = D8 (aperto do joystick)
--   shield_n(3) = D = D5 = esquerda
--
-- Saidas:
--   nivel      : botoes do shield filtrados ('1' = apertado), para os LEDs
--   dir_pulsos : 1 pulso por aperto dos botoes de direcao (cima, dir, baixo, esq)
--   start      : 1 pulso por aperto do K ou do KEY1
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity sincronizador_botoes is
    generic (
        CICLOS : positive := 250_000      -- 10 ms a 25 MHz
    );
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        shield_n    : in  std_logic_vector(6 downto 0);   -- ARDUINO_IO(8 downto 2)
        key_start_n : in  std_logic;                      -- KEY1
        nivel       : out std_logic_vector(6 downto 0);
        dir_pulsos  : out std_logic_vector(3 downto 0);
        start       : out std_logic
    );
end entity;

architecture rtl of sincronizador_botoes is
    signal entrada, nivel_i, pulso_i : std_logic_vector(7 downto 0);
begin
    -- (7) = KEY1, (6:0) = shield; todos passam a ser ativos em '1'
    entrada <= (not key_start_n) & (not shield_n);

    u_debounce : entity work.debounce
        generic map (N => 8, CICLOS => CICLOS)
        port map (clk => clk, rst => rst, entrada => entrada,
                  nivel => nivel_i, pulso => pulso_i);

    nivel      <= nivel_i(6 downto 0);
    dir_pulsos <= pulso_i(3 downto 0);
    start      <= pulso_i(7) or pulso_i(6);     -- KEY1 ou K
end architecture;
