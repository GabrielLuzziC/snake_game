--------------------------------------------------------------------------------
-- fsm_jogo.vhd
-- Maquina de estados do jogo. Estados visiveis: INICIO, JOGANDO, GAME_OVER.
-- Cada estado visivel tem sub-estados que sequenciam as operacoes no corpo da
-- cobra (alguns clocks cada):
--
--  INICIO    : S_REINICIA -> S_REINICIA_ESP -> (sorteio da comida) -> S_INICIO
--              S_INICIO espera 'start'.
--  JOGANDO   : S_JOGANDO espera um tick; no inicio do retraco vertical executa
--              S_DIR      aplica a direcao pedida (ignora inversao de 180 graus)
--              S_PROX     borda? -> GAME_OVER; senao le a celula da frente
--              S_PROX_LE / S_PROX_TESTA: corpo? -> GAME_OVER; comida? -> cresce
--              S_MOVE / S_MOVE_ESP: move a cobra (e pontua, se comeu)
--              se comeu: sorteia nova comida e volta a S_JOGANDO
--  GAME_OVER : S_GAME_OVER congela a tela; 'start' reinicia (volta a INICIO).
--
-- Sorteio da comida (S_SORTEIA..S_COMIDA_ESP): pega x e y do LFSR, descarta
-- posicoes fora da grade, le a celula e so aceita se estiver vazia (nunca cai
-- sobre a cobra); senao tenta de novo com o proximo valor do LFSR.
--
-- Sem tearing: toda escrita na grade so e comandada com vblank = '1', e as
-- sequencias longas (reinicio: ~2050 clocks; passo: ~10 clocks) so comecam no
-- primeiro clock do retraco vertical, que dura 45 linhas = 36000 clocks.
-- Um tick que chega fora do retraco fica pendente ate o proximo.
--
-- Estrutura (dois processos):
--   registradores : guarda o estado atual e os registradores de dados
--   proximo       : logica combinacional do proximo estado (sufixo _p)
--   saidas        : atribuicoes concorrentes (saidas de Moore, mais as que
--                   dependem de vblank, que o corpo precisa ver no mesmo clock)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity fsm_jogo is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        -- entradas do jogador e temporizacao
        start         : in  std_logic;                      -- pulso
        dir_pedida    : in  std_logic_vector(1 downto 0);
        dir_novo      : in  std_logic;                      -- pulso: dir_pedida mudou
        tick          : in  std_logic;                      -- enable de movimento
        vblank        : in  std_logic;
        -- corpo da cobra
        cmd_reiniciar : out std_logic;
        cmd_mover     : out std_logic;
        cmd_comida    : out std_logic;
        crescer       : out std_logic;
        pos_cmd       : out std_logic_vector(10 downto 0);  -- posicao do comando / da consulta
        consulta_val  : in  std_logic_vector(1 downto 0);
        ocupado       : in  std_logic;
        -- detector de colisao
        dir_atual     : out std_logic_vector(1 downto 0);
        det_prox      : in  std_logic_vector(10 downto 0);
        det_fora      : in  std_logic;
        det_bate      : in  std_logic;
        det_comeu     : in  std_logic;
        -- LFSR
        rnd           : in  std_logic_vector(15 downto 0);
        -- pontuacao
        pontua        : out std_logic;
        zera_pontos   : out std_logic;
        -- estado
        comida_pos    : out std_logic_vector(10 downto 0);
        estado        : out std_logic_vector(1 downto 0)    -- 00 INICIO, 01 JOGANDO, 10 GAME_OVER
    );
end entity;

architecture rtl of fsm_jogo is
    type sub_t is (S_REINICIA, S_REINICIA_ESP,
                   S_SORTEIA, S_COMIDA_LE, S_COMIDA_TESTA, S_POE_COMIDA, S_COMIDA_ESP,
                   S_INICIO,
                   S_JOGANDO, S_DIR, S_PROX, S_PROX_LE, S_PROX_TESTA, S_MOVE, S_MOVE_ESP,
                   S_GAME_OVER);

    -- estado atual (registrado) e proximo (combinacional)
    signal s, s_p                         : sub_t := S_REINICIA;
    signal pendente, pendente_p           : std_logic := '0';
    signal dir_atual_r, dir_atual_p       : std_logic_vector(1 downto 0) := DIR_DIREITA;
    signal dir_ped_r, dir_ped_p           : std_logic_vector(1 downto 0) := DIR_DIREITA;
    signal voltar_inicio, voltar_inicio_p : std_logic := '1';
    signal comeu_r, comeu_p               : std_logic := '0';
    signal consulta_r, consulta_p         : std_logic_vector(10 downto 0) := (others => '0');
    signal comida_r, comida_p             : std_logic_vector(10 downto 0) := (others => '0');

    signal vblank_d  : std_logic := '0';
    signal inicio_vb : std_logic;                -- 1o clock do retraco vertical
    signal cand_x    : unsigned(5 downto 0);     -- candidato a comida (do LFSR)
    signal cand_y    : unsigned(4 downto 0);
begin
    inicio_vb <= vblank and not vblank_d;
    cand_x    <= unsigned(rnd(5 downto 0));
    cand_y    <= unsigned(rnd(10 downto 6));

    ---------------------------------------------------------------- registradores
    registradores : process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                s             <= S_REINICIA;
                vblank_d      <= '0';
                pendente      <= '0';
                dir_atual_r   <= DIR_DIREITA;
                dir_ped_r     <= DIR_DIREITA;
                voltar_inicio <= '1';
                comeu_r       <= '0';
            else
                s             <= s_p;
                vblank_d      <= vblank;
                pendente      <= pendente_p;
                dir_atual_r   <= dir_atual_p;
                dir_ped_r     <= dir_ped_p;
                voltar_inicio <= voltar_inicio_p;
                comeu_r       <= comeu_p;
                consulta_r    <= consulta_p;
                comida_r      <= comida_p;
            end if;
        end if;
    end process;

    ---------------------------------------------------------------- proximo estado
    proximo : process (all)
    begin
        -- por padrao tudo mantem o valor
        s_p             <= s;
        pendente_p      <= pendente;
        dir_atual_p     <= dir_atual_r;
        dir_ped_p       <= dir_ped_r;
        voltar_inicio_p <= voltar_inicio;
        comeu_p         <= comeu_r;
        consulta_p      <= consulta_r;
        comida_p        <= comida_r;

        -- em qualquer estado: guarda o tick e a ultima direcao pedida
        if tick = '1' then
            pendente_p <= '1';
        end if;
        if dir_novo = '1' then
            dir_ped_p <= dir_pedida;
        end if;

        case s is
            ---------------------------------------------- reinicio
            when S_REINICIA =>
                if inicio_vb = '1' then               -- cmd_reiniciar sai agora
                    dir_atual_p     <= DIR_DIREITA;
                    dir_ped_p       <= DIR_DIREITA;
                    voltar_inicio_p <= '1';
                    s_p <= S_REINICIA_ESP;
                end if;

            when S_REINICIA_ESP =>
                if ocupado = '0' then
                    s_p <= S_SORTEIA;
                end if;

            ---------------------------------------------- comida
            when S_SORTEIA =>
                if vblank = '1' and cand_x < GRADE_COLS and cand_y < GRADE_LINS then
                    consulta_p <= std_logic_vector(cand_y & cand_x);
                    s_p <= S_COMIDA_LE;
                end if;                               -- senao: tenta o proximo valor

            when S_COMIDA_LE =>                       -- espera a leitura da RAM
                s_p <= S_COMIDA_TESTA;

            when S_COMIDA_TESTA =>
                if consulta_val = CEL_VAZIA then
                    comida_p <= consulta_r;
                    s_p <= S_POE_COMIDA;
                else
                    s_p <= S_SORTEIA;
                end if;

            when S_POE_COMIDA =>
                if vblank = '1' then                  -- cmd_comida sai agora
                    s_p <= S_COMIDA_ESP;
                end if;

            when S_COMIDA_ESP =>
                if ocupado = '0' then
                    if voltar_inicio = '1' then
                        s_p <= S_INICIO;
                    else
                        s_p <= S_JOGANDO;
                    end if;
                end if;

            ---------------------------------------------- inicio
            when S_INICIO =>
                voltar_inicio_p <= '0';
                if start = '1' then
                    pendente_p <= '0';
                    s_p <= S_JOGANDO;
                end if;

            ---------------------------------------------- jogando
            when S_JOGANDO =>
                if (pendente = '1' or tick = '1') and inicio_vb = '1' then
                    pendente_p <= '0';
                    s_p <= S_DIR;
                end if;

            when S_DIR =>                             -- rejeita reversao de 180 graus
                if not oposta(dir_ped_r, dir_atual_r) then
                    dir_atual_p <= dir_ped_r;
                end if;
                s_p <= S_PROX;

            when S_PROX =>
                if det_fora = '1' then
                    s_p <= S_GAME_OVER;
                else
                    consulta_p <= det_prox;
                    s_p <= S_PROX_LE;
                end if;

            when S_PROX_LE =>                         -- espera a leitura da RAM
                s_p <= S_PROX_TESTA;

            when S_PROX_TESTA =>
                if det_bate = '1' then
                    s_p <= S_GAME_OVER;
                else
                    comeu_p <= det_comeu;
                    s_p <= S_MOVE;
                end if;

            when S_MOVE =>
                if vblank = '1' then                  -- cmd_mover sai agora
                    s_p <= S_MOVE_ESP;
                end if;

            when S_MOVE_ESP =>
                if ocupado = '0' then
                    if comeu_r = '1' then
                        s_p <= S_SORTEIA;
                    else
                        s_p <= S_JOGANDO;
                    end if;
                end if;

            ---------------------------------------------- game over
            when S_GAME_OVER =>
                if start = '1' then
                    s_p <= S_REINICIA;
                end if;
        end case;
    end process;

    ---------------------------------------------------------------- saidas
    -- comandos para o corpo (vistos por ele no mesmo clock)
    cmd_reiniciar <= '1' when s = S_REINICIA   and inicio_vb = '1' else '0';
    zera_pontos   <= '1' when s = S_REINICIA   and inicio_vb = '1' else '0';
    cmd_comida    <= '1' when s = S_POE_COMIDA and vblank = '1'    else '0';
    cmd_mover     <= '1' when s = S_MOVE       and vblank = '1'    else '0';
    pontua        <= '1' when s = S_MOVE       and vblank = '1' and comeu_r = '1' else '0';
    crescer       <= comeu_r;
    pos_cmd       <= consulta_r;
    dir_atual     <= dir_atual_r;
    comida_pos    <= comida_r;

    estado <= EST_GAME_OVER when s = S_GAME_OVER else
              EST_INICIO    when s = S_INICIO or s = S_REINICIA or s = S_REINICIA_ESP
                                 or voltar_inicio = '1' else
              EST_JOGANDO;
end architecture;
