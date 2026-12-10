--------------------------------------------------------------------------------
-- gerador_tick.vhd
-- Gera o enable de movimento do jogo (tick_jogo): 1 pulso a cada N quadros
-- de video. O pulso coincide com frame_start, ou seja, cai sempre no inicio
-- do retraco vertical. O jogo continua no mesmo clock de 25 MHz do video
-- (sem clock lento, sem cruzamento de dominios).
--
-- Velocidade (chaves SW1-SW0), com 60 quadros por segundo:
--   00 -> N = 10 ( 6   passos/s)      10 -> N = 6 (10 passos/s)
--   01 -> N =  8 ( 7,5 passos/s)      11 -> N = 4 (15 passos/s)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gerador_tick is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        frame_start : in  std_logic;
        velocidade  : in  std_logic_vector(1 downto 0);   -- SW(1 downto 0)
        tick        : out std_logic
    );
end entity;

architecture rtl of gerador_tick is
    signal quadros : unsigned(4 downto 0);     -- quadros por passo
    signal cnt     : unsigned(4 downto 0) := (others => '0');
    signal fim     : std_logic;
begin
    with velocidade select quadros <=
        to_unsigned(10, 5) when "00",
        to_unsigned(8, 5)  when "01",
        to_unsigned(6, 5)  when "10",
        to_unsigned(4, 5)  when others;

    fim  <= '1' when cnt + 1 >= quadros else '0';
    tick <= frame_start and fim;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt <= (others => '0');
            elsif frame_start = '1' then
                if fim = '1' then
                    cnt <= (others => '0');
                else
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;
end architecture;
