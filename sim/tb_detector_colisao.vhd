--------------------------------------------------------------------------------
-- tb_detector_colisao.vhd
-- Testbench autoverificavel do detector de colisao (combinacional).
--   * proxima posicao nas 4 direcoes
--   * colisao com as 4 bordas (inclusive nos cantos)
--   * colisao com o corpo; celula da cauda nao conta como colisao
--   * comida detectada
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity tb_detector_colisao is
end entity;

architecture sim of tb_detector_colisao is
    signal cabeca, cauda, prox : pos_t := (others => '0');
    signal dir      : direcao_t := DIR_DIREITA;
    signal cel_prox : celula_t  := CEL_VAZIA;
    signal fora, bate, comeu : std_logic;
begin
    dut : entity work.detector_colisao
        port map (cabeca => std_logic_vector(cabeca), cauda => std_logic_vector(cauda),
                  dir => dir, cel_prox => cel_prox,
                  unsigned(prox) => prox, fora => fora, bate => bate, comeu => comeu);

    process
        variable erros : natural := 0;

        procedure caso(hx, hy : natural; d : direcao_t; cel : celula_t; tx, ty : natural;
                       exp_fora, exp_bate, exp_comeu : std_logic;
                       px, py : natural; msg : string) is
        begin
            cabeca   <= mk_pos(hx, hy);
            cauda    <= mk_pos(tx, ty);
            dir      <= d;
            cel_prox <= cel;
            wait for 10 ns;
            if fora /= exp_fora or bate /= exp_bate or comeu /= exp_comeu or
               (exp_fora = '0' and prox /= mk_pos(px, py)) then
                erros := erros + 1;
                report "ERRO: " & msg & "  fora=" & std_logic'image(fora) &
                       " bate=" & std_logic'image(bate) & " comeu=" & std_logic'image(comeu) &
                       " prox=(" & integer'image(to_integer(pos_x(prox))) & "," &
                       integer'image(to_integer(pos_y(prox))) & ")" severity error;
            end if;
        end procedure;
    begin
        --   cabeca   dir           celula      cauda    fora bate comeu  prox
        caso(10, 10, DIR_CIMA,     CEL_VAZIA,  0, 0,    '0', '0', '0',  10,  9, "andar p/ cima");
        caso(10, 10, DIR_BAIXO,    CEL_VAZIA,  0, 0,    '0', '0', '0',  10, 11, "andar p/ baixo");
        caso(10, 10, DIR_ESQUERDA, CEL_VAZIA,  0, 0,    '0', '0', '0',   9, 10, "andar p/ esquerda");
        caso(10, 10, DIR_DIREITA,  CEL_VAZIA,  0, 0,    '0', '0', '0',  11, 10, "andar p/ direita");

        caso(10,  0, DIR_CIMA,     CEL_VAZIA,  0, 0,    '1', '0', '0',   0,  0, "borda superior");
        caso(10, 29, DIR_BAIXO,    CEL_VAZIA,  0, 0,    '1', '0', '0',   0,  0, "borda inferior");
        caso( 0, 10, DIR_ESQUERDA, CEL_VAZIA,  0, 0,    '1', '0', '0',   0,  0, "borda esquerda");
        caso(39, 10, DIR_DIREITA,  CEL_VAZIA,  0, 0,    '1', '0', '0',   0,  0, "borda direita");
        caso( 0,  0, DIR_CIMA,     CEL_VAZIA,  5, 5,    '1', '0', '0',   0,  0, "canto sup. esq. p/ cima");
        caso(39, 29, DIR_DIREITA,  CEL_VAZIA,  5, 5,    '1', '0', '0',   0,  0, "canto inf. dir. p/ direita");
        caso( 0, 29, DIR_DIREITA,  CEL_VAZIA,  5, 5,    '0', '0', '0',   1, 29, "canto inf. esq. p/ direita (ok)");
        caso(39,  0, DIR_BAIXO,    CEL_VAZIA,  5, 5,    '0', '0', '0',  39,  1, "canto sup. dir. p/ baixo (ok)");

        caso(10, 10, DIR_DIREITA,  CEL_CORPO,  3, 3,    '0', '1', '0',  11, 10, "bate no corpo");
        caso(10, 10, DIR_CIMA,     CEL_CORPO, 10, 9,    '0', '0', '0',  10,  9, "entra na celula da cauda");
        caso(10, 10, DIR_CIMA,     CEL_COMIDA, 3, 3,    '0', '0', '1',  10,  9, "come");

        report "======================================================";
        if erros = 0 then
            report "tb_detector_colisao: APROVADO (0 erros)";
        else
            report "tb_detector_colisao: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        wait;
    end process;
end architecture;
