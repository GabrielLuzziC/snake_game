--------------------------------------------------------------------------------
-- dados_jogo.vhd
-- Parte operativa da logica do jogo: os registradores que a maquina de
-- estados (controle_jogo.smf) carrega e as comparacoes que ela testa.
-- A maquina so manda ordens (ld_..., clr_..., reiniciar) e le os resultados
-- (inicio_vb, tem_passo, cand_ok, vazia); quem guarda os dados e este bloco.
--
-- Registradores:
--   vblank_d  : vblank atrasado 1 clock -> inicio_vb = 1o clock do retraco
--   pendente  : guarda um tick que chegou fora do retraco vertical
--   dir_ped   : ultima direcao pedida pelo jogador
--   dir_atual : direcao em que a cobra anda (so muda com ld_dir, e nunca
--               para o lado oposto: a cobra nao da meia-volta)
--   consulta  : celula que esta sendo lida no corpo (pos_cmd)
--               ld_rnd  -> candidato a comida, vindo do LFSR
--               ld_prox -> celula da frente da cabeca, vinda do detector
--   comida    : posicao da comida (carrega a consulta com ld_comida)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity dados_jogo is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        -- entradas
        tick         : in  std_logic;                      -- enable de movimento
        vblank       : in  std_logic;
        dir_pedida   : in  std_logic_vector(1 downto 0);
        dir_novo     : in  std_logic;                      -- pulso: botao de direcao apertado
        rnd          : in  std_logic_vector(15 downto 0);  -- LFSR
        det_prox     : in  std_logic_vector(10 downto 0);  -- celula da frente
        consulta_val : in  std_logic_vector(1 downto 0);   -- conteudo da celula lida
        -- ordens da maquina de estados
        reiniciar    : in  std_logic;
        ld_rnd       : in  std_logic;
        ld_prox      : in  std_logic;
        ld_dir       : in  std_logic;
        clr_pendente : in  std_logic;
        ld_comida    : in  std_logic;
        -- condicoes para a maquina de estados
        inicio_vb    : out std_logic;
        tem_passo    : out std_logic;
        cand_ok      : out std_logic;
        vazia        : out std_logic;
        -- dados
        pos_cmd      : out std_logic_vector(10 downto 0);
        dir_atual    : out std_logic_vector(1 downto 0);
        comida_pos   : out std_logic_vector(10 downto 0)
    );
end entity;

architecture rtl of dados_jogo is
    signal vblank_d    : std_logic := '0';
    signal pendente    : std_logic := '0';
    signal dir_ped_r   : std_logic_vector(1 downto 0) := DIR_DIREITA;
    signal dir_atual_r : std_logic_vector(1 downto 0) := DIR_DIREITA;
    signal consulta_r  : std_logic_vector(10 downto 0) := (others => '0');
    signal comida_r    : std_logic_vector(10 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                vblank_d    <= '0';
                pendente    <= '0';
                dir_ped_r   <= DIR_DIREITA;
                dir_atual_r <= DIR_DIREITA;
            else
                vblank_d <= vblank;

                -- tick pendente (um tick que chega junto com a limpeza vale
                -- para o proximo passo)
                if tick = '1' then
                    pendente <= '1';
                elsif clr_pendente = '1' then
                    pendente <= '0';
                end if;

                -- direcoes
                if reiniciar = '1' then
                    dir_ped_r   <= DIR_DIREITA;
                    dir_atual_r <= DIR_DIREITA;
                else
                    if dir_novo = '1' then
                        dir_ped_r <= dir_pedida;
                    end if;
                    if ld_dir = '1' and not oposta(dir_ped_r, dir_atual_r) then
                        dir_atual_r <= dir_ped_r;
                    end if;
                end if;

                -- celula consultada
                if ld_rnd = '1' then
                    consulta_r <= rnd(10 downto 0);   -- y (5 bits) & x (6 bits)
                elsif ld_prox = '1' then
                    consulta_r <= det_prox;
                end if;

                -- comida
                if ld_comida = '1' then
                    comida_r <= consulta_r;
                end if;
            end if;
        end if;
    end process;

    inicio_vb <= vblank and not vblank_d;
    tem_passo <= pendente or tick;

    -- candidato do LFSR dentro da grade? (x = rnd(5..0), y = rnd(10..6))
    cand_ok <= '1' when unsigned(rnd(5 downto 0)) < GRADE_COLS
                    and unsigned(rnd(10 downto 6)) < GRADE_LINS else '0';
    vazia   <= '1' when consulta_val = CEL_VAZIA else '0';

    pos_cmd    <= consulta_r;
    dir_atual  <= dir_atual_r;
    comida_pos <= comida_r;
end architecture;
