--------------------------------------------------------------------------------
-- debounce.vhd
-- Condicionamento de UM botao mecanico (usado 8 vezes no esquematico
-- sincronizador_botoes.bdf):
--   1) sincronizador de 2 flip-flops (evita metaestabilidade)
--   2) debounce: o nivel so muda depois de ficar CICLOS clocks estavel
--   3) deteccao de borda: 1 pulso de 1 clock a cada aperto
--
-- Entrada ativa em '0' (como os botoes da placa e do shield): o bloco ja
-- inverte. Com clk = 25 MHz, CICLOS = 250000 da 10 ms de filtro.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity debounce is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        botao_n : in  std_logic;   -- botao bruto ('0' = apertado), assincrono
        nivel   : out std_logic;   -- '1' enquanto apertado (ja filtrado)
        pulso   : out std_logic    -- '1' por 1 clock a cada aperto
    );
end entity;

architecture rtl of debounce is
    constant CICLOS : integer := 250000;   -- 10 ms a 25 MHz

    signal sinc1, sinc2 : std_logic := '0';
    signal estavel      : std_logic := '0';
    signal cont         : integer range 0 to CICLOS - 1 := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            sinc1 <= not botao_n;           -- inverte e sincroniza (FF 1)
            sinc2 <= sinc1;                 -- (FF 2)
            pulso <= '0';

            if rst = '1' then
                estavel <= '0';
                cont    <= 0;
            elsif sinc2 = estavel then      -- nada mudou: zera o filtro
                cont <= 0;
            elsif cont = CICLOS - 1 then    -- ficou 10 ms diferente: aceita
                estavel <= sinc2;
                cont    <= 0;
                pulso   <= sinc2;           -- pulso so no aperto
            else
                cont <= cont + 1;
            end if;
        end if;
    end process;

    nivel <= estavel;
end architecture;
