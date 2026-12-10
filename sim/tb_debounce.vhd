--------------------------------------------------------------------------------
-- tb_debounce.vhd
-- Testbench autoverificavel do debounce/detector de borda (CICLOS reduzido).
-- Casos:
--   1) repouso                       -> nenhum pulso
--   2) glitch mais curto que o filtro -> nenhum pulso, nivel nao muda
--   3) aperto com repique + segurar por muitos ciclos -> exatamente 1 pulso
--   4) soltar com repique            -> nenhum pulso, nivel volta a 0
--   5) dois botoes apertados juntos  -> 1 pulso em cada, independentes
-- Em todos: pulso com largura de 1 clock.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_debounce is
end entity;

architecture sim of tb_debounce is
    constant T_CLK  : time     := 40 ns;
    constant CICLOS : positive := 20;

    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal parar   : boolean   := false;
    signal entrada : std_logic_vector(1 downto 0) := "00";
    signal nivel, pulso : std_logic_vector(1 downto 0);

    signal n_pulsos0, n_pulsos1 : natural := 0;
    signal erros_mon : natural := 0;
begin

    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.debounce
        generic map (N => 2, CICLOS => CICLOS)
        port map (clk => clk, rst => rst, entrada => entrada, nivel => nivel, pulso => pulso);

    -- conta pulsos e confere largura de 1 clock
    monitor : process (clk)
        variable pulso_ant : std_logic_vector(1 downto 0) := "00";
    begin
        if rising_edge(clk) then
            if pulso(0) = '1' then n_pulsos0 <= n_pulsos0 + 1; end if;
            if pulso(1) = '1' then n_pulsos1 <= n_pulsos1 + 1; end if;
            if (pulso and pulso_ant) /= "00" then
                erros_mon <= erros_mon + 1;
                report "ERRO: pulso com mais de 1 clock" severity error;
            end if;
            pulso_ant := pulso;
        end if;
    end process;

    estimulo : process
        variable erros : natural := 0;

        procedure espera(n : natural) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk);
            end loop;
        end procedure;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        -- repique: alterna o botao 'b' n vezes, a cada 3 clocks, terminando em 'final'
        procedure repique(b : natural; n : natural; final : std_logic) is
        begin
            for i in 1 to n loop
                entrada(b) <= not final;
                espera(3);
                entrada(b) <= final;
                espera(3);
            end loop;
        end procedure;
    begin
        rst <= '1';
        espera(5);
        rst <= '0';

        -- 1) repouso
        espera(100);
        confere(n_pulsos0 = 0 and n_pulsos1 = 0, "pulso em repouso");

        -- 2) glitch de 5 clocks (< CICLOS)
        entrada(0) <= '1'; espera(5); entrada(0) <= '0';
        espera(3 * CICLOS);
        confere(n_pulsos0 = 0, "glitch curto gerou pulso");
        confere(nivel(0) = '0', "glitch curto mudou o nivel");

        -- 3) aperto com repique e segurado por 2000 clocks
        repique(0, 6, '1');
        espera(2000);
        confere(n_pulsos0 = 1, "aperto longo: pulsos = " & integer'image(n_pulsos0));
        confere(nivel(0) = '1', "aperto longo: nivel nao subiu");

        -- 4) soltar com repique
        repique(0, 6, '0');
        espera(3 * CICLOS);
        confere(n_pulsos0 = 1, "soltar gerou pulso");
        confere(nivel(0) = '0', "soltar: nivel nao desceu");

        -- 5) dois botoes juntos
        entrada <= "11";
        espera(3 * CICLOS);
        entrada <= "00";
        espera(3 * CICLOS);
        confere(n_pulsos0 = 2 and n_pulsos1 = 1,
                "simultaneo: pulsos = " & integer'image(n_pulsos0) & "/" & integer'image(n_pulsos1));

        -- latencia: pulso deve sair ate CICLOS + 4 clocks depois do aperto limpo
        entrada(1) <= '1';
        espera(CICLOS + 4);
        confere(n_pulsos1 = 2, "latencia maior que CICLOS + 4");
        entrada(1) <= '0';
        espera(3 * CICLOS);

        report "======================================================";
        if erros + erros_mon = 0 then
            report "tb_debounce: APROVADO (0 erros)";
        else
            report "tb_debounce: REPROVADO (" & integer'image(erros + erros_mon) & " erros)"
                severity failure;
        end if;
        parar <= true;
        wait;
    end process;

end architecture;
