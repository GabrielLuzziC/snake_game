--------------------------------------------------------------------------------
-- decod_direcao.vhd  (combinacional)
-- Codificador de prioridade: converte os pulsos dos 4 botoes de direcao em
-- um codigo de direcao (dir) e um aviso de pedido novo (novo).
--
--   * Apertos simultaneos (mesmo clock): prioridade fixa
--     cima > direita > baixo > esquerda.
--   * 'novo' vale '1' enquanto algum pulso estiver ativo (1 clock por aperto).
--   * Quem guarda o ultimo pedido e o bloco dados_jogo, que so le 'dir'
--     quando 'novo' = '1'. A rejeicao de inversao de 180 graus tambem fica la.
--
-- Entrada 'pulsos' indexada pelo codigo da direcao (snake_pkg):
--   pulsos(0)=cima  pulsos(1)=direita  pulsos(2)=baixo  pulsos(3)=esquerda
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.snake_pkg.all;

entity decod_direcao is
    port (
        pulsos : in  std_logic_vector(3 downto 0);
        dir    : out std_logic_vector(1 downto 0);
        novo   : out std_logic
    );
end entity;

architecture rtl of decod_direcao is
begin
    dir  <= DIR_CIMA     when pulsos(0) = '1' else
            DIR_DIREITA  when pulsos(1) = '1' else
            DIR_BAIXO    when pulsos(2) = '1' else
            DIR_ESQUERDA;

    novo <= pulsos(0) or pulsos(1) or pulsos(2) or pulsos(3);
end architecture;
