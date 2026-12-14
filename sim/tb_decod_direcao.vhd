--------------------------------------------------------------------------------
-- tb_decod_direcao.vhd
-- Testbench autoverificavel do decodificador de direcao (combinacional).
--   * sem pulsos: novo = '0'
--   * cada botao isolado leva a sua direcao, com novo = '1'
--   * as 16 combinacoes de entrada respeitam a prioridade
--     cima > direita > baixo > esquerda
--   * funcao oposta() do pacote
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity tb_decod_direcao is
end entity;

architecture sim of tb_decod_direcao is
    signal pulsos : std_logic_vector(3 downto 0) := "0000";
    signal dir    : direcao_t;
    signal novo   : std_logic;
begin

    dut : entity work.decod_direcao
        port map (pulsos => pulsos, dir => dir, novo => novo);

    estimulo : process
        variable erros    : natural := 0;
        variable esperado : direcao_t;

        procedure confere(cond : boolean; msg : string) is
        begin
            if not cond then
                erros := erros + 1;
                report "ERRO: " & msg severity error;
            end if;
        end procedure;
    begin
        pulsos <= "0000";
        wait for 10 ns;
        confere(novo = '0', "novo sem nenhum pulso");

        pulsos <= "0001"; wait for 10 ns; confere(dir = DIR_CIMA     and novo = '1', "cima");
        pulsos <= "0010"; wait for 10 ns; confere(dir = DIR_DIREITA  and novo = '1', "direita");
        pulsos <= "0100"; wait for 10 ns; confere(dir = DIR_BAIXO    and novo = '1', "baixo");
        pulsos <= "1000"; wait for 10 ns; confere(dir = DIR_ESQUERDA and novo = '1', "esquerda");

        -- todas as combinacoes: confere a prioridade
        for i in 1 to 15 loop
            pulsos <= std_logic_vector(to_unsigned(i, 4));
            wait for 10 ns;
            if    pulsos(0) = '1' then esperado := DIR_CIMA;
            elsif pulsos(1) = '1' then esperado := DIR_DIREITA;
            elsif pulsos(2) = '1' then esperado := DIR_BAIXO;
            else                       esperado := DIR_ESQUERDA;
            end if;
            confere(dir = esperado and novo = '1',
                    "prioridade com pulsos = " & integer'image(i));
        end loop;

        pulsos <= "0000";
        wait for 10 ns;
        confere(novo = '0', "novo depois de soltar");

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
        wait;
    end process;

end architecture;
