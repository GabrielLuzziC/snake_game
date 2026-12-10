--------------------------------------------------------------------------------
-- snake_pkg.vhd
-- Constantes e funcoes usadas dentro dos blocos do jogo.
--
-- As portas dos blocos usam so std_logic e std_logic_vector, para que o
-- Quartus gere os simbolos (.bsf) e os blocos sejam ligados no esquematico
-- (.bdf). Os codigos abaixo dizem o que cada barramento carrega.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package snake_pkg is
    -- Grade: 40 x 30 celulas de 16 x 16 pixels
    constant GRADE_COLS : natural := 40;
    constant GRADE_LINS : natural := 30;

    -- Posicao de uma celula (barramento de 11 bits): linha(4:0) & coluna(5:0).
    -- Serve direto como endereco da RAM da grade (2048 posicoes), sem
    -- multiplicacao por 40.
    subtype pos_t is unsigned(10 downto 0);
    function mk_pos(x, y : natural) return pos_t;
    function pos_x(p : pos_t) return unsigned;   -- 6 bits
    function pos_y(p : pos_t) return unsigned;   -- 5 bits

    -- Conteudo de uma celula da grade (barramento de 2 bits)
    subtype celula_t is std_logic_vector(1 downto 0);
    constant CEL_VAZIA  : celula_t := "00";
    constant CEL_CORPO  : celula_t := "01";
    constant CEL_CABECA : celula_t := "10";
    constant CEL_COMIDA : celula_t := "11";

    -- Cobra inicial: 3 segmentos na linha 15, cauda em x=17, cabeca em x=19,
    -- andando para a direita.
    constant INI_X    : natural := 17;
    constant INI_Y    : natural := 15;
    constant INI_COMP : natural := 3;

    -- Direcoes (barramento de 2 bits). Duas direcoes sao opostas quando
    -- diferem so no bit 1: CIMA(00) x BAIXO(10) e DIREITA(01) x ESQUERDA(11).
    subtype direcao_t is std_logic_vector(1 downto 0);
    constant DIR_CIMA     : direcao_t := "00";
    constant DIR_DIREITA  : direcao_t := "01";
    constant DIR_BAIXO    : direcao_t := "10";
    constant DIR_ESQUERDA : direcao_t := "11";

    function oposta(a, b : direcao_t) return boolean;

    -- Estado visivel do jogo (barramento de 2 bits)
    subtype estado_t is std_logic_vector(1 downto 0);
    constant EST_INICIO    : estado_t := "00";
    constant EST_JOGANDO   : estado_t := "01";
    constant EST_GAME_OVER : estado_t := "10";
end package;

package body snake_pkg is
    function mk_pos(x, y : natural) return pos_t is
    begin
        return to_unsigned(y, 5) & to_unsigned(x, 6);
    end function;

    function pos_x(p : pos_t) return unsigned is
    begin
        return p(5 downto 0);
    end function;

    function pos_y(p : pos_t) return unsigned is
    begin
        return p(10 downto 6);
    end function;

    function oposta(a, b : direcao_t) return boolean is
    begin
        return a(0) = b(0) and a(1) /= b(1);
    end function;
end package body;
