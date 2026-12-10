--------------------------------------------------------------------------------
-- tb_corpo_cobra.vhd
-- Testbench autoverificavel do corpo da cobra (grade + fila circular).
--   * reiniciar: limpa a grade (inclusive comida antiga) e cria a cobra inicial
--   * mover sem crescer: cabeca e cauda andam, comprimento igual
--   * comer: comprimento +1, cauda parada
--   * cabeca entrando na celula que a cauda esta deixando
--   * 2100 passos em circulo: ponteiros da fila dao a volta (2048) sem erro
--   * porta de video le o mesmo conteudo da grade
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity tb_corpo_cobra is
end entity;

architecture sim of tb_corpo_cobra is
    constant T_CLK : time := 40 ns;
    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal parar : boolean   := false;

    signal cmd_reiniciar, cmd_mover, cmd_comida, crescer : std_logic := '0';
    signal pos_cmd, consulta_pos, vid_pos : pos_t := (others => '0');
    signal ocupado : std_logic;
    signal consulta_val, vid_val : celula_t;
    signal cabeca, cauda : pos_t;
    signal comprimento : unsigned(10 downto 0);
begin
    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.corpo_cobra
        port map (clk => clk, rst => rst,
                  cmd_reiniciar => cmd_reiniciar, cmd_mover => cmd_mover,
                  cmd_comida => cmd_comida, crescer => crescer, pos_cmd => std_logic_vector(pos_cmd),
                  ocupado => ocupado, consulta_pos => std_logic_vector(consulta_pos),
                  consulta_val => consulta_val, vid_pos => std_logic_vector(vid_pos), vid_val => vid_val,
                  unsigned(cabeca) => cabeca, unsigned(cauda) => cauda,
                  unsigned(comprimento) => comprimento);

    process
        variable erros : natural := 0;

        function txt(p : pos_t) return string is
        begin
            return "(" & integer'image(to_integer(pos_x(p))) & "," &
                   integer'image(to_integer(pos_y(p))) & ")";
        end function;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        -- envia um comando e espera terminar
        procedure comando(qual : string; p : pos_t; cresce : std_logic := '0') is
        begin
            wait until falling_edge(clk);
            pos_cmd <= p;
            crescer <= cresce;
            if qual = "reiniciar" then cmd_reiniciar <= '1';
            elsif qual = "mover"  then cmd_mover     <= '1';
            else                       cmd_comida    <= '1';
            end if;
            wait until falling_edge(clk);
            cmd_reiniciar <= '0'; cmd_mover <= '0'; cmd_comida <= '0';
            while ocupado = '1' loop
                wait until falling_edge(clk);
            end loop;
        end procedure;

        -- le uma celula pela porta A (consulta) e pela porta B (video)
        procedure le(x, y : natural; v : out celula_t) is
        begin
            wait until falling_edge(clk);
            consulta_pos <= mk_pos(x, y);
            vid_pos      <= mk_pos(x, y);
            wait until falling_edge(clk);             -- 1 clock de latencia
            v := consulta_val;
            confere(vid_val = consulta_val, "porta de video difere em " & txt(mk_pos(x, y)));
        end procedure;

        procedure espera_cel(x, y : natural; esperado : celula_t; msg : string) is
            variable v : celula_t;
        begin
            le(x, y, v);
            confere(v = esperado, msg & ": celula " & txt(mk_pos(x, y)) & " = " &
                    integer'image(to_integer(unsigned(v))) & ", esperado " &
                    integer'image(to_integer(unsigned(esperado))));
        end procedure;

        procedure espera_cobra(hx, hy, tx, ty, comp : natural; msg : string) is
        begin
            confere(cabeca = mk_pos(hx, hy), msg & ": cabeca " & txt(cabeca));
            confere(cauda = mk_pos(tx, ty),  msg & ": cauda " & txt(cauda));
            confere(comprimento = comp, msg & ": comprimento " &
                    integer'image(to_integer(comprimento)));
        end procedure;

        -- conta celulas ocupadas (corpo + cabeca) e comidas em toda a grade
        procedure conta(n_cobra, n_comida : out natural) is
            variable v : celula_t;
        begin
            n_cobra := 0; n_comida := 0;
            for y in 0 to GRADE_LINS - 1 loop
                for x in 0 to GRADE_COLS - 1 loop
                    le(x, y, v);
                    if v = CEL_CORPO or v = CEL_CABECA then n_cobra := n_cobra + 1; end if;
                    if v = CEL_COMIDA then n_comida := n_comida + 1; end if;
                end loop;
            end loop;
        end procedure;

        variable nc, nf : natural;
        type ciclo_t is array (0 to 3) of pos_t;
        constant CIRCULO : ciclo_t := (mk_pos(20, 15), mk_pos(21, 15), mk_pos(21, 14), mk_pos(20, 14));
    begin
        wait for 3 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';

        -- reiniciar
        comando("reiniciar", mk_pos(0, 0));
        espera_cobra(19, 15, 17, 15, 3, "reiniciar");
        espera_cel(16, 15, CEL_VAZIA,  "reiniciar");
        espera_cel(17, 15, CEL_CORPO,  "reiniciar");
        espera_cel(18, 15, CEL_CORPO,  "reiniciar");
        espera_cel(19, 15, CEL_CABECA, "reiniciar");
        espera_cel(20, 15, CEL_VAZIA,  "reiniciar");

        -- comida antiga deve sumir no proximo reinicio
        comando("comida", mk_pos(5, 5));
        espera_cel(5, 5, CEL_COMIDA, "comida");
        comando("reiniciar", mk_pos(0, 0));
        conta(nc, nf);
        confere(nc = 3 and nf = 0, "reiniciar limpou a grade: cobra=" &
                integer'image(nc) & " comida=" & integer'image(nf));

        -- mover sem crescer
        comando("mover", mk_pos(20, 15));
        espera_cobra(20, 15, 18, 15, 3, "mover");
        espera_cel(17, 15, CEL_VAZIA,  "mover");
        espera_cel(19, 15, CEL_CORPO,  "mover");
        espera_cel(20, 15, CEL_CABECA, "mover");

        -- comer: cresce
        comando("comida", mk_pos(21, 15));
        comando("mover", mk_pos(21, 15), '1');
        espera_cobra(21, 15, 18, 15, 4, "comer");
        espera_cel(18, 15, CEL_CORPO,  "comer");
        espera_cel(20, 15, CEL_CORPO,  "comer");
        espera_cel(21, 15, CEL_CABECA, "comer");

        -- fecha um quadrado 2x2
        comando("mover", mk_pos(21, 14));
        espera_cobra(21, 14, 19, 15, 4, "subir");
        espera_cel(18, 15, CEL_VAZIA, "subir");
        comando("mover", mk_pos(20, 14));
        espera_cobra(20, 14, 20, 15, 4, "esquerda");

        -- cabeca entra na celula que a cauda deixa
        comando("mover", mk_pos(20, 15));
        espera_cobra(20, 15, 21, 15, 4, "perseguir a cauda");
        espera_cel(20, 15, CEL_CABECA, "perseguir a cauda");
        espera_cel(20, 14, CEL_CORPO,  "perseguir a cauda");
        conta(nc, nf);
        confere(nc = 4 and nf = 0, "perseguir a cauda: cobra=" & integer'image(nc));

        -- 2100 passos em circulo: a fila de 2048 posicoes da a volta
        for i in 1 to 2100 loop
            comando("mover", CIRCULO((i) mod 4));
        end loop;
        -- apos 2100 passos (2100 mod 4 = 0): cabeca em CIRCULO(0)
        confere(cabeca = CIRCULO(0) and cauda = CIRCULO(1) and comprimento = 4,
                "volta da fila: cabeca " & txt(cabeca) & " cauda " & txt(cauda));
        espera_cel(20, 15, CEL_CABECA, "volta da fila");
        espera_cel(21, 15, CEL_CORPO,  "volta da fila");
        espera_cel(21, 14, CEL_CORPO,  "volta da fila");
        espera_cel(20, 14, CEL_CORPO,  "volta da fila");
        conta(nc, nf);
        confere(nc = 4, "volta da fila: cobra=" & integer'image(nc));

        report "======================================================";
        if erros = 0 then
            report "tb_corpo_cobra: APROVADO (0 erros)";
        else
            report "tb_corpo_cobra: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        wait;
    end process;
end architecture;
