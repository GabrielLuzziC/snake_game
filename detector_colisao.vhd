--------------------------------------------------------------------------------
-- detector_colisao.vhd  (combinacional)
-- Calcula a proxima posicao da cabeca e classifica o que ha nela.
--
--   prox      : celula para onde a cabeca vai, andando na direcao 'dir'
--   fora      : '1' se o passo sairia da grade (colisao com a borda)
--   bate      : '1' se prox e ocupada pela cobra (colisao com o corpo).
--               Excecao: a celula da cauda nao conta, porque a cauda sai dela
--               no mesmo passo (prox nunca tem comida e cauda ao mesmo tempo).
--   comeu     : '1' se prox tem comida
--
-- 'cel_prox' deve ser o conteudo da grade na posicao 'prox' (lido da RAM).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity detector_colisao is
    port (
        cabeca   : in  std_logic_vector(10 downto 0);
        cauda    : in  std_logic_vector(10 downto 0);
        dir      : in  std_logic_vector(1 downto 0);
        cel_prox : in  std_logic_vector(1 downto 0);
        prox     : out std_logic_vector(10 downto 0);
        fora     : out std_logic;
        bate     : out std_logic;
        comeu    : out std_logic
    );
end entity;

architecture rtl of detector_colisao is
    signal prox_i : pos_t;
begin
    process (all)
        variable x : unsigned(5 downto 0);
        variable y : unsigned(4 downto 0);
    begin
        x := pos_x(unsigned(cabeca));
        y := pos_y(unsigned(cabeca));
        fora <= '0';
        case dir is
            when DIR_CIMA =>
                if y = 0 then fora <= '1'; else y := y - 1; end if;
            when DIR_BAIXO =>
                if y = GRADE_LINS - 1 then fora <= '1'; else y := y + 1; end if;
            when DIR_ESQUERDA =>
                if x = 0 then fora <= '1'; else x := x - 1; end if;
            when others =>  -- DIR_DIREITA
                if x = GRADE_COLS - 1 then fora <= '1'; else x := x + 1; end if;
        end case;
        prox_i <= y & x;
    end process;

    prox  <= std_logic_vector(prox_i);
    bate  <= '1' when (cel_prox = CEL_CORPO or cel_prox = CEL_CABECA)
                  and prox_i /= unsigned(cauda) else '0';
    comeu <= '1' when cel_prox = CEL_COMIDA else '0';
end architecture;
