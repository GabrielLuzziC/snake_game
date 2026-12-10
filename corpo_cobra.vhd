--------------------------------------------------------------------------------
-- corpo_cobra.vhd
-- Bloco "Corpo e comida": guarda o estado do campo e da cobra.
--
-- Duas memorias (inferidas, em blocos M9K):
--   * grade : 2048 x 2 bits, uma celula por posicao (vazia/corpo/cabeca/comida).
--             Porta A: logica do jogo (leitura e escrita).
--             Porta B: so leitura, para o renderizador de video.
--   * fila  : 2048 x 11 bits, fila circular com a posicao de cada segmento,
--             da cauda (ptr_cauda) ate a cabeca (ptr_cabeca). Serve para saber
--             qual celula apagar quando a cobra anda sem crescer.
--
-- Comandos (pulso de 1 clock, aceitos so com ocupado = '0'):
--   cmd_reiniciar : limpa a grade (2048 clocks) e cria a cobra inicial
--   cmd_mover     : move a cabeca para pos_cmd; se crescer = '0', a cauda anda
--                   (4 clocks)
--   cmd_comida    : escreve comida em pos_cmd (2 clocks)
--
-- Consulta: com ocupado = '0', consulta_val traz o conteudo da celula
-- consulta_pos com 1 clock de latencia.
--
-- Ordem das escritas em um movimento: (1) apaga a cauda, (2) cabeca antiga
-- vira corpo, (3) escreve a cabeca nova. Assim a cobra pode entrar na celula
-- que a propria cauda esta deixando no mesmo passo.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity corpo_cobra is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        -- comandos
        cmd_reiniciar : in  std_logic;
        cmd_mover     : in  std_logic;
        cmd_comida    : in  std_logic;
        crescer       : in  std_logic;
        pos_cmd       : in  std_logic_vector(10 downto 0);
        ocupado       : out std_logic;
        -- consulta pela logica do jogo (porta A)
        consulta_pos  : in  std_logic_vector(10 downto 0);
        consulta_val  : out std_logic_vector(1 downto 0);
        -- leitura pelo video (porta B)
        vid_pos       : in  std_logic_vector(10 downto 0);
        vid_val       : out std_logic_vector(1 downto 0);
        -- estado da cobra
        cabeca        : out std_logic_vector(10 downto 0);
        cauda         : out std_logic_vector(10 downto 0);
        comprimento   : out std_logic_vector(10 downto 0)
    );
end entity;

architecture rtl of corpo_cobra is
    type estado_t is (OCIOSO, LIMPA, INI, MOV1, MOV2, MOV3, COMIDA);
    signal estado : estado_t := OCIOSO;

    type grade_ram_t is array (0 to 2047) of celula_t;
    type fila_ram_t  is array (0 to 2047) of pos_t;
    signal grade : grade_ram_t;   -- sem valor inicial: a FSM limpa a grade apos o reset
                                  -- (inicializar RAM exige outro modo de configuracao da MAX 10)
    signal fila  : fila_ram_t;

    -- controle das memorias
    signal g_we    : std_logic;
    signal g_addr  : pos_t;
    signal g_din   : celula_t;
    signal g_q_a, g_q_b : celula_t := CEL_VAZIA;
    signal f_we    : std_logic;
    signal f_waddr, f_raddr : unsigned(10 downto 0);
    signal f_din   : pos_t;
    signal f_q     : pos_t;

    -- registradores
    signal cnt        : unsigned(10 downto 0) := (others => '0');
    signal ptr_cabeca : unsigned(10 downto 0) := (others => '0');
    signal ptr_cauda  : unsigned(10 downto 0) := (others => '0');
    signal cabeca_r   : pos_t := (others => '0');
    signal cauda_r    : pos_t := (others => '0');
    signal comp_r     : unsigned(10 downto 0) := (others => '0');
    signal nova_r     : pos_t := (others => '0');
    signal crescer_r  : std_logic := '0';
begin

    ------------------------------------------------------------ sequenciador
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                estado     <= OCIOSO;
                ptr_cabeca <= (others => '0');
                ptr_cauda  <= (others => '0');
                comp_r     <= (others => '0');
            else
                case estado is
                    when OCIOSO =>
                        if cmd_reiniciar = '1' then
                            cnt    <= (others => '0');
                            estado <= LIMPA;
                        elsif cmd_mover = '1' then
                            nova_r    <= unsigned(pos_cmd);
                            crescer_r <= crescer;
                            estado    <= MOV1;
                        elsif cmd_comida = '1' then
                            nova_r <= unsigned(pos_cmd);
                            estado <= COMIDA;
                        end if;

                    when LIMPA =>                         -- apaga as 2048 celulas
                        cnt <= cnt + 1;
                        if cnt = 2047 then
                            cnt    <= (others => '0');
                            estado <= INI;
                        end if;

                    when INI =>                           -- escreve a cobra inicial
                        cnt <= cnt + 1;
                        if cnt = INI_COMP - 1 then
                            ptr_cauda  <= (others => '0');
                            ptr_cabeca <= to_unsigned(INI_COMP - 1, 11);
                            cauda_r    <= mk_pos(INI_X, INI_Y);
                            cabeca_r   <= mk_pos(INI_X + INI_COMP - 1, INI_Y);
                            comp_r     <= to_unsigned(INI_COMP, 11);
                            estado     <= OCIOSO;
                        end if;

                    when MOV1 =>                          -- (1) apaga a cauda
                        if crescer_r = '0' then
                            ptr_cauda <= ptr_cauda + 1;
                        else
                            comp_r <= comp_r + 1;
                        end if;
                        estado <= MOV2;

                    when MOV2 =>                          -- (2) cabeca antiga vira corpo
                        ptr_cabeca <= ptr_cabeca + 1;
                        if crescer_r = '0' then
                            cauda_r <= f_q;               -- fila[ptr_cauda+1], lida em MOV1
                        end if;
                        estado <= MOV3;

                    when MOV3 =>                          -- (3) cabeca nova
                        cabeca_r <= nova_r;
                        estado   <= OCIOSO;

                    when COMIDA =>
                        estado <= OCIOSO;
                end case;
            end if;
        end if;
    end process;

    ------------------------------------------------------------ controle das RAMs
    process (all)
    begin
        g_we    <= '0';
        g_addr  <= unsigned(consulta_pos);
        g_din   <= CEL_VAZIA;
        f_we    <= '0';
        f_waddr <= ptr_cabeca + 1;
        f_din   <= nova_r;
        case estado is
            when LIMPA =>
                g_we   <= '1';
                g_addr <= cnt;
            when INI =>
                g_we    <= '1';
                g_addr  <= mk_pos(INI_X, INI_Y) + cnt;
                f_we    <= '1';
                f_waddr <= cnt;
                f_din   <= mk_pos(INI_X, INI_Y) + cnt;
                if cnt = INI_COMP - 1 then
                    g_din <= CEL_CABECA;
                else
                    g_din <= CEL_CORPO;
                end if;
            when MOV1 =>
                g_we   <= not crescer_r;
                g_addr <= cauda_r;
            when MOV2 =>
                g_we   <= '1';
                g_addr <= cabeca_r;
                g_din  <= CEL_CORPO;
                f_we   <= '1';
            when MOV3 =>
                g_we   <= '1';
                g_addr <= nova_r;
                g_din  <= CEL_CABECA;
            when COMIDA =>
                g_we   <= '1';
                g_addr <= nova_r;
                g_din  <= CEL_COMIDA;
            when OCIOSO =>
                null;
        end case;
    end process;

    f_raddr <= ptr_cauda + 1;

    ------------------------------------------------------------ memorias
    ram_grade : process (clk)
    begin
        if rising_edge(clk) then
            if g_we = '1' then
                grade(to_integer(g_addr)) <= g_din;
            end if;
            g_q_a <= grade(to_integer(g_addr));
            g_q_b <= grade(to_integer(unsigned(vid_pos)));
        end if;
    end process;

    ram_fila : process (clk)
    begin
        if rising_edge(clk) then
            if f_we = '1' then
                fila(to_integer(f_waddr)) <= f_din;
            end if;
            f_q <= fila(to_integer(f_raddr));
        end if;
    end process;

    ------------------------------------------------------------ saidas
    ocupado      <= '0' when estado = OCIOSO else '1';
    consulta_val <= g_q_a;
    vid_val      <= g_q_b;
    cabeca       <= std_logic_vector(cabeca_r);
    cauda        <= std_logic_vector(cauda_r);
    comprimento  <= std_logic_vector(comp_r);
end architecture;
