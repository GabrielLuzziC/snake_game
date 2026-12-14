--------------------------------------------------------------------------------
-- tb_logica_jogo.vhd
-- Testbench autoverificavel do bloco logica_jogo (esquematico logica_jogo.bdf:
-- controle_jogo (maquina de estados do .smf) + dados_jogo + corpo + colisao +
-- LFSR + pontuacao). O DUT e o VHDL gerado pelo Quartus
-- a partir do .bdf (sim/gerado/logica_jogo.vhd), ou seja, o proprio esquematico.
-- O video e substituido por um gerador de vblank sintetico (quadro de 8000
-- clocks, 3000 de retraco) e o tick chega num periodo que nao e multiplo do
-- quadro (9973 clocks), ou seja, em instantes variados.
--
-- O testbench mantem um MODELO de referencia da cobra (lista de segmentos) e,
-- a cada passo, preve o resultado (move / come / game over) e confere:
-- posicao da cabeca, comprimento, pontuacao, direcao e a grade inteira (lida
-- pela porta de video), que deve bater celula a celula com o modelo.
--
-- Roteiro:
--   1) INICIO: cobra inicial, sem comida, nada se move sem start; o start
--      sorteia a primeira comida
--   2) reversao de 180 graus e ignorada
--   3) persegue e come 5 comidas (cresce 1 por comida, pontua, comida nunca
--      cai sobre a cobra)
--   4) autocolisao -> GAME_OVER, tela congelada
--   5) start -> INICIO com estado limpo; start de novo com o LFSR forcado
--      (sorteio sobre o corpo, fora da grade e numa celula livre)
--   6) colisao com a borda direita -> GAME_OVER
--   7) start -> INICIO
-- Monitor continuo: nenhuma escrita na grade fora do retraco vertical.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity tb_logica_jogo is
end entity;

architecture sim of tb_logica_jogo is
    constant T_CLK     : time    := 40 ns;
    constant QUADRO    : natural := 8000;
    constant N_VBLANK  : natural := 3000;
    constant TICK_PER  : natural := 9973;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal parar : boolean   := false;

    signal start, dir_novo, tick, vblank : std_logic := '0';
    signal dir_pedida : direcao_t := DIR_DIREITA;
    signal vid_pos    : pos_t := (others => '0');
    signal vid_val    : celula_t;
    signal estado     : estado_t;
    signal d2, d1, d0 : unsigned(3 downto 0);
    signal comprimento : unsigned(10 downto 0);
    signal cabeca, comida_pos : pos_t;
    signal dir_atual  : direcao_t;

    signal escritas_fora : natural := 0;   -- escritas na grade com vblank = '0'
    signal escritas      : natural := 0;
    signal ticks_on      : boolean := true;  -- desliga os ticks no passo 5
begin
    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.logica_jogo
        port map (clk => clk, rst => rst, start => start,
                  dir_pedida => dir_pedida, dir_novo => dir_novo,
                  tick => tick, vblank => vblank,
                  vid_pos => std_logic_vector(vid_pos), vid_val => vid_val,
                  estado => estado, unsigned(pontos_cen) => d2,
                  unsigned(pontos_dez) => d1, unsigned(pontos_uni) => d0,
                  unsigned(comprimento) => comprimento, unsigned(cabeca) => cabeca,
                  unsigned(comida_pos) => comida_pos, dir_atual => dir_atual);

    -- vblank sintetico
    quadros : process
    begin
        loop
            for i in 1 to QUADRO - N_VBLANK loop
                wait until rising_edge(clk);
            end loop;
            vblank <= '1';
            for i in 1 to N_VBLANK loop
                wait until rising_edge(clk);
            end loop;
            vblank <= '0';
        end loop;
    end process;

    -- tick em fase variavel em relacao ao quadro
    ticks : process
    begin
        loop
            for i in 1 to TICK_PER - 1 loop
                wait until rising_edge(clk);
            end loop;
            if ticks_on then
                tick <= '1';
            end if;
            wait until rising_edge(clk);
            tick <= '0';
        end loop;
    end process;

    -- monitor: a grade so pode ser escrita durante o retraco vertical
    monitor : process (clk)
        alias g_we is <<signal .tb_logica_jogo.dut.b2v_u_corpo.g_we : std_logic>>;
    begin
        if rising_edge(clk) then
            if g_we = '1' then
                escritas <= escritas + 1;
                if vblank = '0' then
                    escritas_fora <= escritas_fora + 1;
                end if;
            end if;
        end if;
    end process;

    roteiro : process
        type arr_t  is array (0 to 1299) of integer;
        type grade_t is array (0 to 2047) of celula_t;
        variable mx, my  : arr_t;              -- modelo: segmento 0 = cabeca
        variable mlen    : natural;
        variable mdir    : direcao_t;
        variable comidas : natural := 0;
        variable erros   : natural := 0;
        variable gr      : grade_t;
        variable res     : integer;
        variable tent    : natural;

        ------------------------------------------------------------ utilitarios
        function txt(x, y : integer) return string is
        begin
            return "(" & integer'image(x) & "," & integer'image(y) & ")";
        end function;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        procedure clocks(n : natural) is
        begin
            for i in 1 to n loop
                wait until falling_edge(clk);
            end loop;
        end procedure;

        function dx(d : direcao_t) return integer is
        begin
            if d = DIR_DIREITA then return 1; elsif d = DIR_ESQUERDA then return -1; else return 0; end if;
        end function;

        function dy(d : direcao_t) return integer is
        begin
            if d = DIR_BAIXO then return 1; elsif d = DIR_CIMA then return -1; else return 0; end if;
        end function;

        function inversa(d : direcao_t) return direcao_t is
        begin
            return (not d(1)) & d(0);
        end function;

        impure function cx return integer is begin return to_integer(pos_x(comida_pos)); end function;
        impure function cy return integer is begin return to_integer(pos_y(comida_pos)); end function;
        impure function pontos return integer is
        begin
            return to_integer(d2) * 100 + to_integer(d1) * 10 + to_integer(d0);
        end function;

        -- celula (x,y) ocupada pela cobra do modelo? (a cauda sai no mesmo passo)
        impure function no_corpo(x, y : integer) return boolean is
        begin
            for i in 0 to mlen - 2 loop
                if mx(i) = x and my(i) = y then return true; end if;
            end loop;
            return false;
        end function;

        impure function dentro(x, y : integer) return boolean is
        begin
            return x >= 0 and x < GRADE_COLS and y >= 0 and y < GRADE_LINS;
        end function;

        procedure modelo_inicial is
        begin
            mlen := INI_COMP;
            for i in 0 to INI_COMP - 1 loop
                mx(i) := INI_X + INI_COMP - 1 - i;
                my(i) := INI_Y;
            end loop;
            mdir := DIR_DIREITA;
            comidas := 0;
        end procedure;

        ------------------------------------------------------------ entradas
        procedure pede(d : direcao_t) is
        begin
            wait until falling_edge(clk);
            dir_pedida <= d;
            dir_novo   <= '1';
            wait until falling_edge(clk);
            dir_novo   <= '0';
        end procedure;

        procedure aperta_start is
        begin
            wait until falling_edge(clk);
            start <= '1';
            wait until falling_edge(clk);
            start <= '0';
        end procedure;

        -- espera o sorteio escrever a comida na grade (depois do start)
        procedure espera_comida(msg : string) is
            variable e0 : natural;
        begin
            e0 := escritas;
            for i in 1 to 4 * QUADRO loop
                wait until falling_edge(clk);
                if escritas /= e0 then
                    clocks(10);
                    return;
                end if;
            end loop;
            confere(false, msg & ": comida nao foi escrita (timeout)");
        end procedure;

        ------------------------------------------------------------ varredura
        -- le a grade toda pela porta de video e compara com o modelo
        procedure varre(msg : string; com_comida : boolean := true) is
            variable n_cobra, n_comida : natural := 0;
            variable esperado : celula_t;
        begin
            for y in 0 to GRADE_LINS - 1 loop
                for x in 0 to GRADE_COLS - 1 loop
                    wait until falling_edge(clk);
                    vid_pos <= mk_pos(x, y);
                    wait until falling_edge(clk);
                    gr(y * 64 + x) := vid_val;
                    if vid_val = CEL_CORPO or vid_val = CEL_CABECA then n_cobra := n_cobra + 1; end if;
                    if vid_val = CEL_COMIDA then n_comida := n_comida + 1; end if;
                end loop;
            end loop;
            confere(n_cobra = mlen, msg & ": celulas da cobra na grade = " &
                    integer'image(n_cobra) & ", modelo = " & integer'image(mlen));
            if com_comida then
                confere(n_comida = 1, msg & ": comidas na grade = " & integer'image(n_comida));
                confere(dentro(cx, cy) and gr(cy * 64 + cx) = CEL_COMIDA,
                        msg & ": comida fora do lugar " & txt(cx, cy));
            else
                confere(n_comida = 0, msg & ": nao devia haver comida, ha " & integer'image(n_comida));
            end if;
            for i in 0 to mlen - 1 loop
                if i = 0 then esperado := CEL_CABECA; else esperado := CEL_CORPO; end if;
                confere(gr(my(i) * 64 + mx(i)) = esperado,
                        msg & ": segmento " & integer'image(i) & " " & txt(mx(i), my(i)) &
                        " nao esta na grade");
            end loop;
        end procedure;

        ------------------------------------------------------------ um passo
        -- pede a direcao d, preve o resultado pelo modelo e confere o DUT.
        -- res: 0 = andou, 1 = comeu, 2 = game over
        procedure passo(d : direcao_t; msg : string; res : out integer) is
            variable ef   : direcao_t;
            variable nx, ny, hx0, hy0, espera : integer;
            variable prev_morte, prev_come : boolean;
            variable h0 : pos_t;
        begin
            pede(d);
            -- modelo
            if oposta(d, mdir) then ef := mdir; else ef := d; end if;
            nx := mx(0) + dx(ef);
            ny := my(0) + dy(ef);
            prev_morte := not dentro(nx, ny) or no_corpo(nx, ny);
            prev_come  := not prev_morte and nx = cx and ny = cy;

            -- espera o DUT andar ou morrer
            h0 := cabeca;
            espera := 0;
            loop
                wait until falling_edge(clk);
                espera := espera + 1;
                exit when cabeca /= h0 or estado = EST_GAME_OVER;
                if espera > 4 * QUADRO then
                    confere(false, msg & ": DUT nao andou (timeout)");
                    res := 2;
                    return;
                end if;
            end loop;

            if estado = EST_GAME_OVER then
                confere(prev_morte, msg & ": GAME_OVER inesperado indo para " & txt(nx, ny));
                confere(cabeca = h0, msg & ": cabeca mudou na colisao");
                res := 2;
                return;
            end if;

            confere(not prev_morte, msg & ": deveria ter colidido em " & txt(nx, ny));
            mdir := ef;
            if prev_come then
                mlen := mlen + 1;
                comidas := comidas + 1;
            end if;
            for i in mlen - 1 downto 1 loop
                mx(i) := mx(i - 1);
                my(i) := my(i - 1);
            end loop;
            mx(0) := nx;
            my(0) := ny;

            confere(cabeca = mk_pos(nx, ny), msg & ": cabeca em " &
                    txt(to_integer(pos_x(cabeca)), to_integer(pos_y(cabeca))) &
                    ", esperado " & txt(nx, ny));
            confere(dir_atual = mdir, msg & ": direcao atual errada");
            confere(comprimento = mlen, msg & ": comprimento " &
                    integer'image(to_integer(comprimento)) & ", esperado " & integer'image(mlen));
            confere(pontos = comidas, msg & ": pontos " & integer'image(pontos) &
                    ", esperado " & integer'image(comidas));
            -- espera a nova comida (se comeu) e confere a grade inteira
            clocks(200);
            varre(msg);
            if prev_come then res := 1; else res := 0; end if;
        end procedure;

        ------------------------------------------------------------ piloto
        -- escolhe uma direcao rumo a comida, sem reverter, sem bater
        impure function escolhe return direcao_t is
            type lista_t is array (0 to 5) of direcao_t;
            variable cand : lista_t;
            variable n : natural := 0;
            variable nx, ny : integer;
        begin
            if cx > mx(0) then cand(n) := DIR_DIREITA;  n := n + 1; end if;
            if cx < mx(0) then cand(n) := DIR_ESQUERDA; n := n + 1; end if;
            if cy > my(0) then cand(n) := DIR_BAIXO;    n := n + 1; end if;
            if cy < my(0) then cand(n) := DIR_CIMA;     n := n + 1; end if;
            cand(n) := DIR_CIMA;     cand(n + 1) := DIR_DIREITA;
            -- completa com as demais (repeticoes nao atrapalham)
            for k in 0 to n + 1 loop
                nx := mx(0) + dx(cand(k));
                ny := my(0) + dy(cand(k));
                if not oposta(cand(k), mdir) and dentro(nx, ny) and not no_corpo(nx, ny) then
                    return cand(k);
                end if;
            end loop;
            for k in 0 to 3 loop
                nx := mx(0) + dx(std_logic_vector(to_unsigned(k, 2)));
                ny := my(0) + dy(std_logic_vector(to_unsigned(k, 2)));
                if not oposta(std_logic_vector(to_unsigned(k, 2)), mdir) and dentro(nx, ny)
                   and not no_corpo(nx, ny) then
                    return std_logic_vector(to_unsigned(k, 2));
                end if;
            end loop;
            return mdir;
        end function;

        -- celula livre para manobra (sem corpo, sem comida, dentro da grade)
        impure function livre(x, y : integer) return boolean is
        begin
            return dentro(x, y) and not no_corpo(x, y) and not (x = cx and y = cy);
        end function;

        -- valor do LFSR dentro do DUT, para forcar sorteios dirigidos
        alias rnd_ext is <<signal .tb_logica_jogo.dut.rnd : std_logic_vector(15 downto 0)>>;
        function rnd_de(x, y : natural) return std_logic_vector is
        begin
            return std_logic_vector(to_unsigned(y * 64 + x, 16));
        end function;

        variable d0m, d1m : direcao_t;
        variable ok : boolean;
        variable hx, hy : integer;
    begin
        rst <= '1';
        clocks(10);
        rst <= '0';

        ------------------------------------------------ 1) INICIO
        modelo_inicial;
        clocks(3 * QUADRO);
        confere(estado = EST_INICIO, "1) estado apos reset nao e INICIO");
        confere(cabeca = mk_pos(19, 15) and comprimento = 3 and pontos = 0,
                "1) cobra inicial errada");
        varre("1) INICIO", com_comida => false);
        clocks(3 * QUADRO);                               -- ticks chegam, mas sem start
        confere(cabeca = mk_pos(19, 15) and estado = EST_INICIO, "1) cobra andou sem start");

        aperta_start;
        clocks(2);
        confere(estado = EST_JOGANDO, "1) start nao levou a JOGANDO");
        espera_comida("1) primeira comida");
        confere(cabeca = mk_pos(19, 15), "1) cobra andou antes da primeira comida");
        varre("1) primeira comida");

        ------------------------------------------------ 2) reversao de 180 graus
        passo(DIR_ESQUERDA, "2) reversao", res);           -- andando p/ direita
        confere(res /= 2 and mx(0) = 20 and dir_atual = DIR_DIREITA,
                "2) reversao de 180 graus nao foi ignorada");

        ------------------------------------------------ 3) come 5 comidas
        tent := 0;
        while comidas < 5 and tent < 300 loop
            passo(escolhe, "3) comida " & integer'image(comidas + 1), res);
            tent := tent + 1;
            exit when res = 2;
        end loop;
        confere(comidas = 5 and estado = EST_JOGANDO,
                "3) nao comeu 5 comidas (" & integer'image(comidas) & ")");
        report "tb_logica_jogo: 5 comidas em " & integer'image(tent) & " passos, comprimento " &
               integer'image(to_integer(comprimento));

        ------------------------------------------------ 4) autocolisao
        -- manobra em U: perpendicular, inversa da atual, inversa da perpendicular
        -- -> a cabeca volta para a celula logo atras de onde estava (corpo)
        tent := 0;
        loop
            d0m := mdir;
            ok := false;
            for k in 0 to 1 loop
                if d0m(0) = '1' then          -- horizontal: tenta cima/baixo
                    if k = 0 then d1m := DIR_CIMA; else d1m := DIR_BAIXO; end if;
                else                          -- vertical: tenta direita/esquerda
                    if k = 0 then d1m := DIR_DIREITA; else d1m := DIR_ESQUERDA; end if;
                end if;
                hx := mx(0) + dx(d1m);
                hy := my(0) + dy(d1m);
                if livre(hx, hy) and livre(hx - dx(d0m), hy - dy(d0m)) then
                    ok := true;
                    exit;
                end if;
            end loop;
            exit when ok or tent > 20;
            passo(escolhe, "4) posicionando", res);   -- anda mais um pouco e tenta de novo
            tent := tent + 1;
        end loop;
        confere(ok, "4) nao achou espaco para a manobra");
        passo(d1m, "4) manobra 1", res);
        passo(inversa(d0m), "4) manobra 2", res);
        passo(inversa(d1m), "4) manobra 3 (bate)", res);
        confere(res = 2 and estado = EST_GAME_OVER, "4) autocolisao nao deu GAME_OVER");
        hx := to_integer(pos_x(cabeca));
        clocks(3 * QUADRO);
        confere(estado = EST_GAME_OVER and to_integer(pos_x(cabeca)) = hx,
                "4) tela nao ficou congelada no GAME_OVER");

        ------------------------------------------------ 5) reinicio + sorteio dirigido
        -- Depois do start, o LFSR e forcado a apontar para: (a) uma celula do
        -- corpo, (b) uma posicao fora da grade, (c) uma celula livre. A comida
        -- so pode aparecer em (c). Os ticks ficam desligados para a cobra nao
        -- andar enquanto a grade e conferida.
        aperta_start;
        clocks(3 * QUADRO);
        modelo_inicial;
        confere(estado = EST_INICIO, "5) start apos GAME_OVER nao levou a INICIO");
        confere(cabeca = mk_pos(19, 15) and comprimento = 3 and pontos = 0,
                "5) reinicio nao limpou o estado");
        varre("5) INICIO sem comida", com_comida => false);
        ticks_on <= false;
        rnd_ext <= force rnd_de(18, 15);                  -- (a) corpo da cobra inicial
        aperta_start;
        clocks(2 * QUADRO);
        confere(estado = EST_JOGANDO, "5) start nao levou a JOGANDO");
        varre("5a) sorteio sobre o corpo", com_comida => false);
        rnd_ext <= force rnd_de(45, 5);                   -- (b) x = 45 fora da grade
        clocks(2 * QUADRO);
        varre("5b) sorteio fora da grade", com_comida => false);
        rnd_ext <= force rnd_de(25, 20);                  -- (c) celula livre
        clocks(2 * QUADRO);
        rnd_ext <= release;
        confere(comida_pos = mk_pos(25, 20), "5c) comida nao foi para a celula livre");
        varre("5c) sorteio em celula livre");
        ticks_on <= true;

        ------------------------------------------------ 6) borda direita
        tent := 0;
        loop
            passo(DIR_DIREITA, "6) rumo a borda", res);
            tent := tent + 1;
            exit when res = 2 or tent > 25;
        end loop;
        confere(res = 2 and estado = EST_GAME_OVER and pos_x(cabeca) = GRADE_COLS - 1,
                "6) colisao com a borda direita");

        ------------------------------------------------ 7) volta ao INICIO
        aperta_start;
        clocks(3 * QUADRO);
        confere(estado = EST_INICIO and comprimento = 3, "7) segundo reinicio");

        ------------------------------------------------ resultado
        report "tb_logica_jogo: escritas na grade = " & integer'image(escritas) &
               ", fora do retraco = " & integer'image(escritas_fora);
        confere(escritas > 0 and escritas_fora = 0, "escrita na grade fora do retraco vertical");

        report "======================================================";
        if erros = 0 then
            report "tb_logica_jogo: APROVADO (0 erros)";
        else
            report "tb_logica_jogo: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        wait;
    end process;
end architecture;
