--------------------------------------------------------------------------------
-- tb_lfsr.vhd
-- Testbench autoverificavel do LFSR.
--   * nunca passa pelo estado nulo
--   * periodo maximo: volta a semente apos exatamente 65535 clocks
--   * todas as 1200 celulas da grade 40x30 aparecem como candidatas a comida
--     (x = bits 5..0, y = bits 10..6), entao a comida pode cair em qualquer lugar
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_lfsr is
end entity;

architecture sim of tb_lfsr is
    constant T_CLK : time := 40 ns;
    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal parar : boolean   := false;
    signal q     : std_logic_vector(15 downto 0);
begin
    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.lfsr port map (clk => clk, rst => rst, q => q);

    process
        variable erros    : natural := 0;
        variable semente  : std_logic_vector(15 downto 0);
        variable periodo  : natural := 0;
        variable visto    : std_logic_vector(0 to 2047) := (others => '0');
        variable x, y     : natural;
        variable celulas  : natural := 0;
        variable aceitos  : natural := 0;
    begin
        rst <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        rst <= '0';
        semente := q;

        for i in 1 to 70000 loop
            wait until falling_edge(clk);
            if q = x"0000" then
                erros := erros + 1;
                report "ERRO: LFSR no estado nulo" severity error;
            end if;
            x := to_integer(unsigned(q(5 downto 0)));
            y := to_integer(unsigned(q(10 downto 6)));
            if x < 40 and y < 30 then
                aceitos := aceitos + 1;
                if visto(y * 64 + x) = '0' then
                    visto(y * 64 + x) := '1';
                    celulas := celulas + 1;
                end if;
            end if;
            if q = semente and periodo = 0 then
                periodo := i;
            end if;
        end loop;

        report "tb_lfsr: periodo = " & integer'image(periodo) &
               ", celulas da grade alcancadas = " & integer'image(celulas) &
               ", candidatos validos = " & integer'image(aceitos * 100 / 70000) & "%";
        if periodo /= 65535 then
            erros := erros + 1;
            report "ERRO: periodo diferente de 65535" severity error;
        end if;
        if celulas /= 1200 then
            erros := erros + 1;
            report "ERRO: nem todas as celulas sao sorteaveis" severity error;
        end if;

        report "======================================================";
        if erros = 0 then
            report "tb_lfsr: APROVADO (0 erros)";
        else
            report "tb_lfsr: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        wait;
    end process;
end architecture;
