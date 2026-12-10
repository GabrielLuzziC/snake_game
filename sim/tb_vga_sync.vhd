--------------------------------------------------------------------------------
-- tb_vga_sync.vhd
-- Testbench autoverificavel do gerador VGA.
-- Simula 3 quadros completos e confere, a partir das saidas:
--   * periodo de HSYNC = 800 clocks, largura = 96
--   * periodo de VSYNC = 800*525 clocks, largura = 2 linhas (1600 clocks)
--   * front/back porch horizontais (16 e 48) em relacao a cor, que sai do
--     renderizador com ATRASO clocks de latencia
--   * front/back porch verticais (10 e 33 linhas)
--   * 640*480 pixels visiveis por quadro, x < 640 e y < 480 neles
--   * exatamente 1 frame_start por quadro, em (x,y) = (0,480)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vga_sync is
    generic (ATRASO : positive := 2);   -- mesmo ATRASO_SYNC usado no top
end entity;

architecture sim of tb_vga_sync is
    constant T_CLK   : time    := 40 ns;  -- 25 MHz
    constant H_TOTAL : natural := 800;
    constant V_TOTAL : natural := 525;
    constant N_QUADROS : natural := 3;

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal fim         : boolean   := false;
    signal parar       : boolean   := false;
    signal hsync, vsync, video_on, vblank, frame_start : std_logic;
    signal x, y        : unsigned(9 downto 0);
begin

    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.vga_sync
        generic map (ATRASO_SYNC => ATRASO)
        port map (clk => clk, rst => rst, hsync => hsync, vsync => vsync,
                  unsigned(x) => x, unsigned(y) => y, video_on => video_on, vblank => vblank,
                  frame_start => frame_start);

    estimulo : process
    begin
        rst <= '1';
        wait for 5 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';
        -- espera N quadros completos (+ uma margem)
        for i in 1 to N_QUADROS loop
            wait until rising_edge(clk) and frame_start = '1';
        end loop;
        wait for 10 * T_CLK;
        fim <= true;
        wait for 3 * T_CLK;
        parar <= true;
        wait;
    end process;

    verificador : process (clk)
        variable ciclo        : natural := 0;
        variable erros        : natural := 0;
        variable hs_ant, vs_ant, vid_d_ant : std_logic := '1';
        variable vid_pipe     : std_logic_vector(1 to ATRASO) := (others => '0');  -- modelo do renderizador
        variable vid_d        : std_logic := '0';
        variable t_hs_desce, t_hs_sobe : integer := -1;
        variable t_vs_desce, t_vs_sobe : integer := -1;
        variable t_vid_desce  : integer := -1;
        variable t_frame      : integer := -1;
        variable pix_quadro   : natural := 0;
        variable n_frames     : natural := 0;
        variable n_hs, n_vs   : natural := 0;
        variable reportado    : boolean := false;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO @ ciclo " & integer'image(ciclo) & ": " & msg severity error;
            end if;
        end procedure;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                ciclo := 0;
            else
                ciclo := ciclo + 1;

                -- ---------------- HSYNC ----------------
                if hs_ant = '1' and hsync = '0' then
                    n_hs := n_hs + 1;
                    if t_hs_desce >= 0 then
                        confere(ciclo - t_hs_desce = H_TOTAL,
                                "periodo HSYNC = " & integer'image(ciclo - t_hs_desce));
                    end if;
                    if t_vid_desce >= 0 and vblank = '0' then
                        confere(ciclo - t_vid_desce = 16,
                                "front porch H = " & integer'image(ciclo - t_vid_desce));
                    end if;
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
                    -- front porch vertical: 10 linhas entre o fim da area visivel e o sync
                    confere(t_frame >= 0 and ciclo - t_frame = 10 * H_TOTAL + ATRASO,
                            "front porch V (clocks) = " & integer'image(ciclo - t_frame));
                    t_vs_desce := ciclo;
                end if;
                if vs_ant = '0' and vsync = '1' then
                    confere(ciclo - t_vs_desce = 2 * H_TOTAL,
                            "largura VSYNC = " & integer'image(ciclo - t_vs_desce));
                    t_vs_sobe := ciclo;
                end if;

                -- ------- porches relativos a cor registrada -------
                if vid_d_ant = '1' and vid_d = '0' then
                    t_vid_desce := ciclo;
                end if;
                if vid_d_ant = '0' and vid_d = '1' then
                    if x = ATRASO and y = 0 then
                        -- primeira linha do quadro: back porch vertical = 33 linhas
                        confere(t_vs_sobe < 0 or ciclo - t_vs_sobe = 33 * H_TOTAL,
                                "back porch V (clocks) = " & integer'image(ciclo - t_vs_sobe));
                    else
                        confere(ciclo - t_hs_sobe = 48,
                                "back porch H = " & integer'image(ciclo - t_hs_sobe));
                    end if;
                end if;

                -- ---------------- area visivel ----------------
                if video_on = '1' then
                    pix_quadro := pix_quadro + 1;
                    confere(x < 640 and y < 480, "pixel visivel fora de 640x480");
                    confere(vblank = '0', "vblank ativo na area visivel");
                end if;

                -- ---------------- frame_start ----------------
                if frame_start = '1' then
                    confere(x = 0 and y = 480, "frame_start fora de (0,480)");
                    confere(vblank = '1', "frame_start sem vblank");
                    if t_frame >= 0 then
                        confere(ciclo - t_frame = H_TOTAL * V_TOTAL, "periodo do frame_start");
                    end if;
                    if n_frames > 0 then
                        confere(pix_quadro = 640 * 480,
                                "pixels visiveis no quadro = " & integer'image(pix_quadro));
                    end if;
                    pix_quadro := 0;
                    n_frames := n_frames + 1;
                    t_frame := ciclo;
                end if;

                vid_d_ant := vid_d;
                vid_pipe  := video_on & vid_pipe(1 to ATRASO - 1);
                vid_d     := vid_pipe(ATRASO);
                hs_ant    := hsync;
                vs_ant    := vsync;
            end if;

            if fim and not reportado then
                reportado := true;
                report "======================================================";
                report "tb_vga_sync: quadros=" & integer'image(n_frames) &
                       "  pulsos HSYNC=" & integer'image(n_hs) &
                       "  pulsos VSYNC=" & integer'image(n_vs);
                if erros = 0 and n_frames = N_QUADROS and n_vs = N_QUADROS - 1 then  -- o sync vem 10 linhas apos o frame_start
                    report "tb_vga_sync: APROVADO (0 erros)";
                else
                    report "tb_vga_sync: REPROVADO (" & integer'image(erros) & " erros)"
                        severity failure;
                end if;
                report "======================================================";
            end if;
        end if;
    end process;

end architecture;

