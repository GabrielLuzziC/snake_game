--------------------------------------------------------------------------------
-- tb_sincronismo_vga.vhd
-- Testbench autoverificavel do video: esquematico sincronismo_vga.bdf
-- (VGA_drvr da disciplina + 2 FF no sincronismo + sinais_quadro) ligado ao
-- renderizador de verdade, com a grade vazia (a tela inteira tem cor: fundo
-- e moldura). Tudo e medido nos sinais que vao para o monitor:
--   * HSYNC: periodo 800 clocks, largura 96
--   * VSYNC: periodo 800*525 clocks, largura 2 linhas (1600 clocks)
--   * porches horizontais pela cor: 48 clocks do fim do HSYNC ate a cor,
--     640 pixels com cor, 16 clocks da ultima cor ate o HSYNC
--   * porches verticais: 33 linhas (pulsos de HSYNC) do fim do VSYNC ate a
--     primeira linha com cor e 10 linhas (+ a linha corrente) depois da ultima
--   * moldura alinhada: pixels 0, 1, 638 e 639 de cada linha com a cor da borda
--   * 640*480 pixels com cor por quadro
--   * frame_start: 1 por quadro, no 1o clock do vblank; vblank dura 45 linhas
--     e nunca coincide com video_on
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sincronismo_vga is
end entity;

architecture sim of tb_sincronismo_vga is
    constant T_CLK     : time    := 40 ns;  -- 25 MHz
    constant H_TOTAL   : natural := 800;
    constant V_TOTAL   : natural := 525;
    constant N_QUADROS : natural := 3;
    constant BORDA     : std_logic_vector(11 downto 0) := x"557";

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal fim   : boolean   := false;
    signal parar : boolean   := false;
    signal hsync, vsync, video_on, vblank, frame_start : std_logic;
    signal x, y    : std_logic_vector(9 downto 0);
    signal vid_pos : std_logic_vector(10 downto 0);
    signal r, g, b : std_logic_vector(3 downto 0);
    signal cor     : std_logic_vector(11 downto 0);
begin

    clk <= not clk after T_CLK / 2 when not parar else '0';
    cor <= r & g & b;

    dut : entity work.sincronismo_vga
        port map (clk => clk, rst => rst, hsync => hsync, vsync => vsync, x => x, y => y,
                  video_on => video_on, vblank => vblank, frame_start => frame_start);

    render : entity work.renderizador
        port map (clk => clk, x => x, y => y, video_on => video_on, estado => "01",
                  vid_pos => vid_pos, vid_val => "00", r => r, g => g, b => b);

    estimulo : process
    begin
        rst <= '1';
        wait for 5 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';
        for i in 1 to N_QUADROS + 1 loop
            wait until rising_edge(clk) and frame_start = '1';
        end loop;
        fim <= true;
        wait for 3 * T_CLK;
        parar <= true;
        wait;
    end process;

    verificador : process (clk)
        variable ciclo      : natural := 0;
        variable erros      : natural := 0;
        variable hs_ant, vs_ant, vb_ant : std_logic := '1';
        variable tem_cor, tem_cor_ant   : boolean := false;
        variable t_hs_desce, t_hs_sobe  : integer := -1;
        variable t_vs_desce, t_vs_sobe  : integer := -1;
        variable t_cor_sobe, t_cor_desce : integer := -1;
        variable t_frame, t_vb_sobe     : integer := -1;
        variable linhas_desde_vs   : integer := -1;   -- pulsos de HSYNC desde o fim do VSYNC
        variable linhas_desde_cor  : integer := -1;   -- pulsos de HSYNC desde a ultima cor
        variable pix_linha, pix_quadro, linhas_cor : natural := 0;
        variable n_frames, n_hs, n_vs, n_linhas_ok : natural := 0;
        variable primeira_do_quadro : boolean := true;
        variable cor_ant1, cor_ant2 : std_logic_vector(11 downto 0) := (others => '0');
        variable reportado : boolean := false;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                if erros < 20 then
                    report "ERRO @ ciclo " & integer'image(ciclo) & ": " & msg severity error;
                end if;
            end if;
        end procedure;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                ciclo := 0;
            else
                ciclo   := ciclo + 1;
                tem_cor := cor /= x"000";

                -- ---------------- HSYNC ----------------
                if hs_ant = '1' and hsync = '0' then
                    n_hs := n_hs + 1;
                    if t_hs_desce >= 0 then
                        confere(ciclo - t_hs_desce = H_TOTAL,
                                "periodo HSYNC = " & integer'image(ciclo - t_hs_desce));
                    end if;
                    if t_cor_desce > t_hs_desce and t_hs_desce >= 0 then
                        confere(ciclo - t_cor_desce = 16,
                                "front porch H = " & integer'image(ciclo - t_cor_desce));
                    end if;
                    if linhas_desde_vs >= 0 then linhas_desde_vs := linhas_desde_vs + 1; end if;
                    if linhas_desde_cor >= 0 then linhas_desde_cor := linhas_desde_cor + 1; end if;
                    t_hs_desce := ciclo;
                end if;
                if hs_ant = '0' and hsync = '1' then
                    confere(ciclo - t_hs_desce = 96,
                            "largura HSYNC = " & integer'image(ciclo - t_hs_desce));
                    t_hs_sobe := ciclo;
                end if;

                -- ---------------- VSYNC ----------------
                if vs_ant = '1' and vsync = '0' then
                    n_vs := n_vs + 1;
                    if t_vs_desce >= 0 then
                        confere(ciclo - t_vs_desce = H_TOTAL * V_TOTAL,
                                "periodo VSYNC = " & integer'image(ciclo - t_vs_desce));
                    end if;
                    if linhas_desde_cor >= 0 then
                        confere(linhas_desde_cor = 11,
                                "front porch V = " & integer'image(linhas_desde_cor) &
                                " pulsos de HSYNC (esperado 1 + 10 linhas)");
                    end if;
                    t_vs_desce := ciclo;
                end if;
                if vs_ant = '0' and vsync = '1' then
                    confere(ciclo - t_vs_desce = 2 * H_TOTAL,
                            "largura VSYNC = " & integer'image(ciclo - t_vs_desce));
                    t_vs_sobe := ciclo;
                    linhas_desde_vs := 0;
                end if;

                -- ---------------- cor (o que o monitor ve) ----------------
                if tem_cor and not tem_cor_ant then           -- comeco de uma linha com imagem
                    t_cor_sobe := ciclo;
                    pix_linha  := 0;
                    confere(t_hs_sobe >= 0 and ciclo - t_hs_sobe = 48,
                            "back porch H = " & integer'image(ciclo - t_hs_sobe));
                    if primeira_do_quadro and linhas_desde_vs >= 0 then
                        confere(linhas_desde_vs = 33,
                                "back porch V = " & integer'image(linhas_desde_vs) & " linhas");
                    end if;
                    primeira_do_quadro := false;
                    confere(cor = BORDA, "pixel 0 da linha sem a cor da moldura");
                end if;
                if tem_cor then
                    pix_linha  := pix_linha + 1;
                    pix_quadro := pix_quadro + 1;
                    if pix_linha = 2 then
                        confere(cor = BORDA, "pixel 1 da linha sem a cor da moldura");
                    end if;
                end if;
                if tem_cor_ant and not tem_cor then           -- fim da linha com imagem
                    t_cor_desce := ciclo;
                    linhas_cor  := linhas_cor + 1;
                    linhas_desde_cor := 0;
                    confere(pix_linha = 640, "pixels com cor na linha = " & integer'image(pix_linha));
                    confere(cor_ant1 = BORDA and cor_ant2 = BORDA,
                            "pixels 638/639 da linha sem a cor da moldura");
                end if;

                -- ---------------- vblank e frame_start ----------------
                confere(not (video_on = '1' and vblank = '1'), "vblank junto com video_on");
                if vb_ant = '0' and vblank = '1' then
                    confere(frame_start = '1', "vblank subiu sem frame_start");
                    t_vb_sobe := ciclo;
                end if;
                if vb_ant = '1' and vblank = '0' and t_vb_sobe >= 0 then
                    confere(ciclo - t_vb_sobe = 45 * H_TOTAL,
                            "duracao do vblank = " & integer'image(ciclo - t_vb_sobe));
                end if;
                if frame_start = '1' then
                    confere(vblank = '1' and vb_ant = '0', "frame_start fora do 1o clock do vblank");
                    if t_frame >= 0 then
                        confere(ciclo - t_frame = H_TOTAL * V_TOTAL, "periodo do frame_start");
                        n_frames := n_frames + 1;
                    end if;
                    t_frame := ciclo;
                end if;
                -- um quadro inteiro de imagem termina antes do proximo VSYNC
                if vs_ant = '1' and vsync = '0' and n_vs > 1 then
                    confere(pix_quadro = 640 * 480,
                            "pixels com cor no quadro = " & integer'image(pix_quadro));
                    confere(linhas_cor = 480, "linhas com cor no quadro = " & integer'image(linhas_cor));
                    n_linhas_ok := n_linhas_ok + 1;
                end if;
                if vs_ant = '1' and vsync = '0' then
                    pix_quadro := 0;
                    linhas_cor := 0;
                    primeira_do_quadro := true;
                end if;

                cor_ant2    := cor_ant1;
                cor_ant1    := cor;
                tem_cor_ant := tem_cor;
                hs_ant      := hsync;
                vs_ant      := vsync;
                vb_ant      := vblank;
            end if;

            if fim and not reportado then
                reportado := true;
                report "======================================================";
                report "tb_sincronismo_vga: quadros=" & integer'image(n_frames) &
                       "  pulsos HSYNC=" & integer'image(n_hs) &
                       "  pulsos VSYNC=" & integer'image(n_vs) &
                       "  quadros conferidos=" & integer'image(n_linhas_ok);
                if erros = 0 and n_frames = N_QUADROS and n_linhas_ok >= N_QUADROS - 1 then
                    report "tb_sincronismo_vga: APROVADO (0 erros)";
                else
                    report "tb_sincronismo_vga: REPROVADO (" & integer'image(erros) & " erros)"
                        severity failure;
                end if;
                report "======================================================";
            end if;
        end if;
    end process;

end architecture;
