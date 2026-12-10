--------------------------------------------------------------------------------
-- decod_direcao.vhd
-- Converte os pulsos dos 4 botoes de direcao do shield em uma direcao pedida.
--
--   * Vale o ultimo botao apertado (a direcao fica guardada ate outro aperto).
--   * Apertos simultaneos (mesmo clock): prioridade fixa
--     cima > direita > baixo > esquerda.
--   * 'novo' pulsa 1 clock quando chega um pedido.
--   * A rejeicao de inversao de 180 graus fica na FSM do jogo, que conhece a
--     direcao em que a cobra realmente esta andando.
--
-- Entrada 'pulsos' indexada pelo codigo da direcao (snake_pkg):
--   pulsos(0)=cima  pulsos(1)=direita  pulsos(2)=baixo  pulsos(3)=esquerda
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.snake_pkg.all;

entity decod_direcao is
    port (
        clk    : in  std_logic;
        rst    : in  std_logic;
        pulsos : in  std_logic_vector(3 downto 0);
        dir    : out std_logic_vector(1 downto 0);
        novo   : out std_logic
    );
end entity;

architecture rtl of decod_direcao is
    signal dir_r  : direcao_t := DIR_DIREITA;
    signal novo_r : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            novo_r <= '0';
            if rst = '1' then
                dir_r <= DIR_DIREITA;                -- direcao inicial da cobra
            elsif pulsos(0) = '1' then
                dir_r <= DIR_CIMA;     novo_r <= '1';
            elsif pulsos(1) = '1' then
                dir_r <= DIR_DIREITA;  novo_r <= '1';
            elsif pulsos(2) = '1' then
                dir_r <= DIR_BAIXO;    novo_r <= '1';
            elsif pulsos(3) = '1' then
                dir_r <= DIR_ESQUERDA; novo_r <= '1';
            end if;
        end if;
    end process;

    dir  <= dir_r;
    novo <= novo_r;
end architecture;
