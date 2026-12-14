--------------------------------------------------------------------------------
-- tb_sistema.vhd
-- Simulacao do sistema completo (item 5.2 da proposta): o top-level inteiro
-- (PLL, VGA, botoes, jogo, renderizador, displays) com clock de 50 MHz e
-- temporizacao VGA real (640x480 @ 60 Hz). O DUT e o VHDL gerado pelo Quartus
-- a partir do esquematico snake_game.bdf (sim/gerado/snake_game.vhd).
--
-- O testbench age so como o jogador: aperta botoes do shield e da placa e
-- observa as saidas: LEDs, displays de 7 segmentos e a IMAGEM VGA. Um processo
-- de captura le a cor no centro de cada celula da grade em cada quadro, e o
-- roteiro confere a cobra, a comida e o fundo pelo que aparece na tela.
--
-- Roteiro (fluxo INICIO -> JOGANDO -> GAME_OVER -> INICIO):
--   1) apos o reset: LED de INICIO, pontuacao 000, cobra inicial, sem comida
--   2) start pelo botao K do shield -> JOGANDO, e a primeira comida aparece
--   3) a cobra anda para a direita e come 2 comidas: cresce e pontua 001, 002
--   4) cima, esquerda, baixo pelos botoes A, D, C -> bate no proprio corpo
--      -> GAME_OVER (LED, fundo vermelho, cabeca laranja, imagem congelada)
--   5) start pelo KEY1 -> INICIO com estado limpo (sem comida)
--
-- Para tornar o teste deterministico, o valor do LFSR e forcado durante o
-- sorteio das comidas (a comida cai bem na frente da cobra).
-- Os botoes passam pelo debounce real (10 ms): cada aperto segura o botao
-- por 12 ms e espera mais 12 ms depois de soltar.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity tb_sistema is
end entity;

architecture sim of tb_sistema is
    constant T_CLK50 : time := 20 ns;
    constant N_CEL   : natural := GRADE_COLS * GRADE_LINS;

    signal clk50 : std_logic := '0';
    signal parar : boolean   := false;

    signal KEY        : std_logic_vector(1 downto 0) := "11";
    signal SW         : std_logic_vector(9 downto 0) := "0000000011";  -- velocidade maxima
    signal ARDUINO_IO : std_logic_vector(8 downto 2) := (others => '1');  -- pull-up: solto
    signal LEDR       : std_logic_vector(9 downto 0);
    signal HEX0, HEX1, HEX2, HEX3, HEX4, HEX5 : std_logic_vector(7 downto 0);
    signal VGA_R, VGA_G, VGA_B : std_logic_vector(3 downto 0);
    signal VGA_HS, VGA_VS : std_logic;

    -- quadro capturado: cor (RGB 12 bits) no centro de cada celula
    type tela_t is array (0 to N_CEL - 1) of std_logic_vector(11 downto 0);
    signal tela      : tela_t := (others => (others => '0'));
    signal n_quadros : natural := 0;
begin
    clk50 <= not clk50 after T_CLK50 / 2 when not parar else '0';

    dut : entity work.snake_game
        port map (MAX10_CLK1_50 => clk50, KEY => KEY, SW => SW, ARDUINO_IO => ARDUINO_IO,
                  LEDR => LEDR, HEX0 => HEX0, HEX1 => HEX1, HEX2 => HEX2, HEX3 => HEX3,
                  HEX4 => HEX4, HEX5 => HEX5, VGA_R => VGA_R, VGA_G => VGA_G, VGA_B => VGA_B,
                  VGA_HS => VGA_HS, VGA_VS => VGA_VS);

    ----------------------------------------------------------------------------
    -- Captura da imagem: guarda a cor do pixel (8,8) de cada celula 16x16.
    -- A cor sai 2 clocks depois das coordenadas (latencia do renderizador).
    ----------------------------------------------------------------------------
    captura : process
        alias clk_pix     is <<signal .tb_sistema.dut.clk_pix     : std_logic>>;
        alias x_pix       is <<signal .tb_sistema.dut.x           : std_logic_vector(9 downto 0)>>;
        alias y_pix       is <<signal .tb_sistema.dut.y           : std_logic_vector(9 downto 0)>>;
        alias frame_start is <<signal .tb_sistema.dut.frame_start : std_logic>>;
        type coord_t is array (1 to 2) of unsigned(9 downto 0);
        variable px, py : coord_t := (others => (others => '1'));
        variable t : tela_t := (others => (others => '0'));
        variable cx, cy : natural;
    begin
        wait until rising_edge(clk_pix);
        -- valores lidos aqui sao os de antes da borda
        if px(2) < 640 and py(2) < 480 and px(2)(3 downto 0) = 8 and py(2)(3 downto 0) = 8 then
            cx := to_integer(px(2)(9 downto 4));
            cy := to_integer(py(2)(8 downto 4));
            t(cy * GRADE_COLS + cx) := VGA_R & VGA_G & VGA_B;
        end if;
        if frame_start = '1' then          -- quadro completo desenhado
            tela      <= t;
            n_quadros <= n_quadros + 1;
        end if;
        px := unsigned(x_pix) & px(1);
        py := unsigned(y_pix) & py(1);
    end process;

    ----------------------------------------------------------------------------
    roteiro : process
        alias rnd_ext is <<signal .tb_sistema.dut.b2v_u_jogo.rnd : std_logic_vector(15 downto 0)>>;
        variable erros : natural := 0;
        variable hx, hy : integer;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        function rnd_de(x, y : natural) return std_logic_vector is
        begin
            return std_logic_vector(to_unsigned(y * 64 + x, 16));
        end function;

        function txt(x, y : integer) return string is
        begin
            return "(" & integer'image(x) & "," & integer'image(y) & ")";
        end function;

        -- 7 segmentos (ativo em '0') -> digito; -1 se nao for digito
        function digito(s : std_logic_vector(7 downto 0)) return integer is
        begin
            case s(6 downto 0) is
                when "1000000" => return 0;  when "1111001" => return 1;
                when "0100100" => return 2;  when "0110000" => return 3;
                when "0011001" => return 4;  when "0010010" => return 5;
                when "0000010" => return 6;  when "1111000" => return 7;
                when "0000000" => return 8;  when "0010000" => return 9;
                when others    => return -1;
            end case;
        end function;

        impure function placar return integer is
        begin
            if digito(HEX2) < 0 or digito(HEX1) < 0 or digito(HEX0) < 0 then
                return -1;
            end if;
            return digito(HEX2) * 100 + digito(HEX1) * 10 + digito(HEX0);
        end function;

        -- classifica a cor de uma celula da tela
        impure function cel(x, y : natural) return character is
            variable c : std_logic_vector(11 downto 0);
        begin
            c := tela(y * GRADE_COLS + x);
            case c is
                when x"9F3" => return 'H';      -- cabeca
                when x"F80" => return 'X';      -- cabeca no game over
                when x"0B0" => return 'C';      -- corpo
                when x"F11" => return 'F';      -- comida
                when x"113" => return 'i';      -- fundo INICIO
                when x"111" => return 'j';      -- fundo JOGANDO
                when x"400" => return 'g';      -- fundo GAME_OVER
                when others => return '?';
            end case;
        end function;

        impure function conta(ch : character) return natural is
            variable n : natural := 0;
        begin
            for y in 0 to GRADE_LINS - 1 loop
                for x in 0 to GRADE_COLS - 1 loop
                    if cel(x, y) = ch then n := n + 1; end if;
                end loop;
            end loop;
            return n;
        end function;

        procedure acha_cabeca(x, y : out integer) is
        begin
            x := -1; y := -1;
            for j in 0 to GRADE_LINS - 1 loop
                for i in 0 to GRADE_COLS - 1 loop
                    if cel(i, j) = 'H' or cel(i, j) = 'X' then x := i; y := j; end if;
                end loop;
            end loop;
        end procedure;

        procedure quadros(n : natural) is
        begin
            for i in 1 to n loop
                wait on n_quadros;
            end loop;
        end procedure;

        -- confere a tela: cobra (lista da cabeca para a cauda), comida, fundo
        type lista_t is array (natural range <>) of integer;
        procedure confere_tela(xs, ys : lista_t; fx, fy : integer; fundo : character;
                               cab : character; msg : string) is
            variable esp : character;
        begin
            for i in xs'range loop
                if i = xs'low then esp := cab; else esp := 'C'; end if;
                confere(cel(xs(i), ys(i)) = esp, msg & ": celula " & txt(xs(i), ys(i)) &
                        " = '" & cel(xs(i), ys(i)) & "', esperado '" & esp & "'");
            end loop;
            confere(conta('C') = xs'length - 1, msg & ": corpo com " &
                    integer'image(conta('C')) & " celulas na tela, esperado " &
                    integer'image(xs'length - 1));
            confere(conta('H') + conta('X') = 1, msg & ": numero de cabecas na tela");
            if fx >= 0 then
                confere(cel(fx, fy) = 'F' and conta('F') = 1, msg & ": comida em " & txt(fx, fy));
            end if;
            confere(conta(fundo) = N_CEL - xs'length - conta('F'),
                    msg & ": cor de fundo errada (esperado '" & fundo & "')");
            confere(conta('?') = 0, msg & ": cores desconhecidas na tela");
        end procedure;

        -- aperta um botao do shield (indice 2..8 = D2..D8), ativo em '0'
        procedure aperta(d : natural) is
        begin
            ARDUINO_IO(d) <= '0';
            wait for 12 ms;              -- mais que o filtro de 10 ms
            ARDUINO_IO(d) <= '1';
            wait for 12 ms;
        end procedure;

        -- espera a cabeca sair de (x0,y0) na tela; devolve a nova posicao
        procedure espera_passo(x0, y0 : integer; x, y : out integer; msg : string) is
            variable n : natural := 0;
        begin
            loop
                quadros(1);
                acha_cabeca(x, y);
                exit when x /= x0 or y /= y0 or LEDR(8) = '1';
                n := n + 1;
                if n > 12 then
                    confere(false, msg & ": a cobra nao andou");
                    exit;
                end if;
            end loop;
        end procedure;
    begin
        ------------------------------------------------ 1) INICIO
        rnd_ext <= force rnd_de(21, 15);           -- 1a comida bem na frente da cobra
        KEY(0) <= '0';
        wait for 2 us;
        KEY(0) <= '1';
        quadros(3);
        confere(LEDR(9) = '1', "1) PLL nao travou");
        confere(LEDR(7) = '1' and LEDR(8) = '0', "1) LED de INICIO apagado");
        confere(placar = 0, "1) placar nao mostra 000");
        confere_tela((19, 18, 17), (15, 15, 15), -1, -1, 'i', 'H', "1) tela inicial");
        confere(conta('F') = 0, "1) nao devia haver comida antes do start");

        ------------------------------------------------ 2) start pelo botao K (D8)
        aperta(8);
        quadros(1);
        confere(LEDR(7) = '0' and LEDR(8) = '0', "2) start nao levou a JOGANDO");
        quadros(1);                                -- a 1a comida ja esta na tela
        confere(cel(21, 15) = 'F' and conta('F') = 1, "2) primeira comida fora de (21,15)");
        rnd_ext <= force rnd_de(22, 15);           -- 2a comida logo depois

        ------------------------------------------------ 3) anda e come 2 comidas
        espera_passo(19, 15, hx, hy, "3) passo 1");
        confere(hx = 20 and hy = 15, "3) passo 1 foi para " & txt(hx, hy));
        quadros(1);
        confere_tela((20, 19, 18), (15, 15, 15), 21, 15, 'j', 'H', "3) passo 1");

        espera_passo(20, 15, hx, hy, "3) passo 2");
        confere(hx = 21 and hy = 15, "3) passo 2 foi para " & txt(hx, hy));
        quadros(1);
        confere_tela((21, 20, 19, 18), (15, 15, 15, 15), 22, 15, 'j', 'H', "3) comeu a 1a");
        confere(placar = 1, "3) placar apos a 1a comida = " & integer'image(placar));
        rnd_ext <= force rnd_de(5, 5);             -- 3a comida longe

        espera_passo(21, 15, hx, hy, "3) passo 3");
        confere(hx = 22 and hy = 15, "3) passo 3 foi para " & txt(hx, hy));
        quadros(1);
        confere_tela((22, 21, 20, 19, 18), (15, 15, 15, 15, 15), 5, 5, 'j', 'H', "3) comeu a 2a");
        confere(placar = 2, "3) placar apos a 2a comida = " & integer'image(placar));
        rnd_ext <= release;

        ------------------------------------------------ 4) autocolisao
        aperta(2);                                 -- A = cima
        espera_passo(22, 15, hx, hy, "4) cima");
        confere(hx = 22 and hy = 14, "4) cima foi para " & txt(hx, hy));
        aperta(5);                                 -- D = esquerda
        espera_passo(22, 14, hx, hy, "4) esquerda");
        confere(hx = 21 and hy = 14, "4) esquerda foi para " & txt(hx, hy));
        aperta(4);                                 -- C = baixo: (21,15) e corpo
        espera_passo(21, 14, hx, hy, "4) baixo");
        quadros(2);
        confere(LEDR(8) = '1' and LEDR(7) = '0', "4) LED de GAME_OVER apagado");
        confere_tela((21, 22, 22, 21, 20), (14, 14, 15, 15, 15), 5, 5, 'g', 'X', "4) game over");
        confere(placar = 2, "4) placar mudou no game over");
        quadros(10);                               -- imagem congelada
        acha_cabeca(hx, hy);
        confere(hx = 21 and hy = 14 and LEDR(8) = '1', "4) a cobra andou depois do game over");

        ------------------------------------------------ 5) start pelo KEY1 -> INICIO
        KEY(1) <= '0';
        wait for 12 ms;
        KEY(1) <= '1';
        wait for 12 ms;
        quadros(3);
        confere(LEDR(7) = '1' and LEDR(8) = '0', "5) reinicio nao levou a INICIO");
        confere(placar = 0, "5) placar nao zerou");
        confere_tela((19, 18, 17), (15, 15, 15), -1, -1, 'i', 'H', "5) tela apos reinicio");
        confere(conta('F') = 0, "5) nao devia haver comida no INICIO");

        report "======================================================";
        if erros = 0 then
            report "tb_sistema: APROVADO (0 erros)";
        else
            report "tb_sistema: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        std.env.stop;      -- o modelo da PLL continuaria gerando eventos
        wait;
    end process;
end architecture;
