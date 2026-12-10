--------------------------------------------------------------------------------
-- tb_decod_direcao.vhd
-- Testbench autoverificavel do decodificador de direcao.
--   * direcao inicial apos reset = direita
--   * cada botao isolado leva a sua direcao, com 1 pulso em 'novo'
--   * sem apertos, a direcao se mantem
--   * apertos simultaneos respeitam a prioridade cima > direita > baixo > esquerda
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.snake_pkg.all;

entity tb_decod_direcao is
end entity;

architecture sim of tb_decod_direcao is
    constant T_CLK : time := 40 ns;
    signal clk    : std_logic := '0';
    signal rst    : std_logic := '1';
    signal parar  : boolean   := false;
    signal pulsos : std_logic_vector(3 downto 0) := "0000";
    signal dir    : direcao_t;
    signal novo   : std_logic;
begin

    clk <= not clk after T_CLK / 2 when not parar else '0';

    dut : entity work.decod_direcao
        port map (clk => clk, rst => rst, pulsos => pulsos, dir => dir, novo => novo);

    estimulo : process
        variable erros : natural := 0;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;

        -- aplica um pulso de 1 clock e confere o resultado no clock seguinte
        procedure aperta(p : std_logic_vector(3 downto 0); esperado : direcao_t; msg : string) is
        begin
            wait until falling_edge(clk);
            pulsos <= p;
            wait until falling_edge(clk);
            pulsos <= "0000";
            confere(dir = esperado, msg & ": direcao errada");
            confere(novo = '1', msg & ": sem pulso 'novo'");
            wait until falling_edge(clk);
            confere(novo = '0', msg & ": 'novo' com mais de 1 clock");
        end procedure;
    begin
        rst <= '1';
        wait for 5 * T_CLK;
        wait until falling_edge(clk);
        rst <= '0';
        confere(dir = DIR_DIREITA, "direcao inicial");

        aperta("0001", DIR_CIMA,     "cima");
        aperta("0010", DIR_DIREITA,  "direita");
        aperta("0100", DIR_BAIXO,    "baixo");
        aperta("1000", DIR_ESQUERDA, "esquerda");

        wait for 50 * T_CLK;
        confere(dir = DIR_ESQUERDA and novo = '0', "direcao nao se manteve sem apertos");

        aperta("1111", DIR_CIMA,     "simultaneo todos");
        aperta("1010", DIR_DIREITA,  "simultaneo direita+esquerda");
        aperta("1100", DIR_BAIXO,    "simultaneo baixo+esquerda");

        -- reset volta para a direita
        rst <= '1';
        wait until falling_edge(clk);
        rst <= '0';
        confere(dir = DIR_DIREITA, "direcao apos reset");

        -- funcao oposta() do pacote
        confere(oposta(DIR_CIMA, DIR_BAIXO) and oposta(DIR_DIREITA, DIR_ESQUERDA) and
                not oposta(DIR_CIMA, DIR_DIREITA) and not oposta(DIR_BAIXO, DIR_BAIXO),
                "funcao oposta()");

        report "======================================================";
        if erros = 0 then
            report "tb_decod_direcao: APROVADO (0 erros)";
        else
            report "tb_decod_direcao: REPROVADO (" & integer'image(erros) & " erros)" severity failure;
        end if;
        parar <= true;
        wait;
    end process;

end architecture;
