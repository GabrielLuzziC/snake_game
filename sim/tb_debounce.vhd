--------------------------------------------------------------------------------
-- tb_debounce.vhd
-- Testbench autoverificavel do debounce de 1 botao, com o filtro real de
-- 10 ms (250000 clocks de 25 MHz). Botao ativo em '0'.
-- Casos:
--   1) repouso                        -> nenhum pulso
--   2) glitch mais curto que o filtro -> nenhum pulso, nivel nao muda
--   3) aperto com repique + segurar por 50 ms -> exatamente 1 pulso
--   4) soltar com repique             -> nenhum pulso, nivel volta a 0
--   5) latencia: pulso sai 10 ms (+ poucos clocks) depois do aperto limpo
-- Em todos: pulso com largura de 1 clock.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_debounce is
end entity;

architecture sim of tb_debounce is
    constant T_CLK  : time     := 40 ns;
    constant CICLOS : positive := 250000;     -- igual a constante do debounce

    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal parar   : boolean   := false;
    signal botao_n : std_logic := '1';        -- solto
    signal nivel, pulso : std_logic;

    signal n_pulsos  : natural := 0;
    signal erros_mon : natural := 0;
begin

    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.debounce
        port map (clk => clk, rst => rst, botao_n => botao_n, nivel => nivel, pulso => pulso);

    -- conta pulsos e confere largura de 1 clock
    monitor : process (clk)
        variable pulso_ant : std_logic := '0';
    begin
        if rising_edge(clk) then
            if pulso = '1' then n_pulsos <= n_pulsos + 1; end if;
            if pulso = '1' and pulso_ant = '1' then
                erros_mon <= erros_mon + 1;
                report "ERRO: pulso com mais de 1 clock" severity error;
            end if;
            pulso_ant := pulso;
        end if;
    end process;

    estimulo : process
        variable erros : natural := 0;
        variable n0    : natural;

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

        -- repique: alterna o botao n vezes, a cada 2000 clocks (80 us),
        -- terminando no nivel 'final'
        procedure repique(n : natural; final : std_logic) is
        begin
            for i in 1 to n loop
                botao_n <= not final;
                espera(2000);
                botao_n <= final;
                espera(2000);
            end loop;
        end procedure;
    begin
        rst <= '1';
        espera(5);
        rst <= '0';

        -- 1) repouso
        espera(1000);
        confere(n_pulsos = 0, "pulso em repouso");

        -- 2) glitch de 5 ms (< 10 ms)
        botao_n <= '0'; espera(CICLOS / 2); botao_n <= '1';
        espera(CICLOS + 100);
        confere(n_pulsos = 0, "glitch curto gerou pulso");
        confere(nivel = '0', "glitch curto mudou o nivel");

        -- 3) aperto com repique e segurado por 50 ms
        repique(6, '0');
        espera(5 * CICLOS);
        confere(n_pulsos = 1, "aperto longo: pulsos = " & integer'image(n_pulsos));
        confere(nivel = '1', "aperto longo: nivel nao subiu");

        -- 4) soltar com repique
        repique(6, '1');
        espera(CICLOS + 100);
        confere(n_pulsos = 1, "soltar gerou pulso");
        confere(nivel = '0', "soltar: nivel nao desceu");

        -- 5) latencia: o pulso sai entre 10 ms e 10 ms + 4 clocks
        n0 := n_pulsos;
        botao_n <= '0';
        espera(CICLOS - 10);
        confere(n_pulsos = n0, "pulso antes de 10 ms");
        espera(14);
        confere(n_pulsos = n0 + 1, "latencia maior que 10 ms + 4 clocks");
        botao_n <= '1';
        espera(CICLOS + 100);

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
