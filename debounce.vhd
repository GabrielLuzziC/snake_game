--------------------------------------------------------------------------------
-- debounce.vhd
-- Condicionamento de N botoes mecanicos (usado dentro do sincronizador_botoes):
--   1) sincronizador de 2 flip-flops (evita metaestabilidade)
--   2) debounce: o nivel so muda depois de ficar CICLOS clocks estavel
--   3) deteccao de borda: 1 pulso de 1 clock a cada aperto
--
-- Entradas ativas em '1' (inverter no top se o botao for ativo em '0').
-- Com clk = 25 MHz, CICLOS = 250_000 da 10 ms de filtro.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debounce is
    generic (
        N      : positive := 1;
        CICLOS : positive := 250_000
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        entrada : in  std_logic_vector(N - 1 downto 0);  -- bruto, assincrono
        nivel   : out std_logic_vector(N - 1 downto 0);  -- filtrado
        pulso   : out std_logic_vector(N - 1 downto 0)   -- 1 clock por aperto
    );
end entity;

architecture rtl of debounce is
    type cont_vetor_t is array (0 to N - 1) of natural range 0 to CICLOS - 1;

    signal sinc1, sinc2 : std_logic_vector(N - 1 downto 0) := (others => '0');
    signal estavel      : std_logic_vector(N - 1 downto 0) := (others => '0');
    signal pulso_r      : std_logic_vector(N - 1 downto 0) := (others => '0');
    signal cont         : cont_vetor_t := (others => 0);
begin

    process (clk)
    begin
        if rising_edge(clk) then
            sinc1 <= entrada;
            sinc2 <= sinc1;

            if rst = '1' then
                estavel <= (others => '0');
                pulso_r <= (others => '0');
                cont    <= (others => 0);
            else
                for i in 0 to N - 1 loop
                    pulso_r(i) <= '0';
                    if sinc2(i) = estavel(i) then
                        cont(i) <= 0;                    -- sem mudanca: zera o filtro
                    elsif cont(i) = CICLOS - 1 then
                        estavel(i) <= sinc2(i);          -- mudanca confirmada
                        cont(i)    <= 0;
                        pulso_r(i) <= sinc2(i);          -- pulso so no aperto
                    else
                        cont(i) <= cont(i) + 1;
                    end if;
                end loop;
            end if;
        end if;
    end process;

    nivel <= estavel;
    pulso <= pulso_r;
end architecture;
