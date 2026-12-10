--------------------------------------------------------------------------------
-- tb_pontuacao_bcd.vhd
-- Testbench autoverificavel da pontuacao BCD.
--   * conta de 0 a 120 conferindo o valor a cada incremento (passa por 9->10
--     e 99->100) e que nenhum digito sai de 0..9
--   * zera volta a 000
--   * satura em 999
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_pontuacao_bcd is
end entity;

architecture sim of tb_pontuacao_bcd is
    constant T_CLK : time := 40 ns;
    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal parar : boolean   := false;
    signal zera, inc : std_logic := '0';
    signal d2, d1, d0 : unsigned(3 downto 0);
begin
    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.pontuacao_bcd
        port map (clk => clk, rst => rst, zera => zera, inc => inc, unsigned(d2) => d2, unsigned(d1) => d1, unsigned(d0) => d0);

    process
        variable erros : natural := 0;

        impure function valor return integer is
        begin
            return to_integer(d2) * 100 + to_integer(d1) * 10 + to_integer(d0);
        end function;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        procedure incrementa is
        begin
            wait until falling_edge(clk);
            inc <= '1';
            wait until falling_edge(clk);
            inc <= '0';
        end procedure;
    begin
        wait until falling_edge(clk);
        rst <= '0';
        confere(valor = 0, "valor inicial");

        for i in 1 to 120 loop
            incrementa;
            confere(d2 <= 9 and d1 <= 9 and d0 <= 9, "digito BCD invalido em " & integer'image(i));
            confere(valor = i, "esperado " & integer'image(i) & ", obtido " & integer'image(valor));
        end loop;

        wait until falling_edge(clk);
        zera <= '1';
        wait until falling_edge(clk);
        zera <= '0';
        confere(valor = 0, "zera");

        for i in 1 to 1005 loop
            incrementa;
        end loop;
        confere(valor = 999, "saturacao em 999: obtido " & integer'image(valor));

        report "======================================================";
        if erros = 0 then
            report "tb_pontuacao_bcd: APROVADO (0 erros)";
        else
            report "tb_pontuacao_bcd: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        wait;
    end process;
end architecture;
