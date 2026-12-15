--------------------------------------------------------------------------------
-- sinais_quadro.vhd
-- Sinais de quadro que o jogo precisa e o VGA_drvr da disciplina nao tem.
--
-- Fora da area visivel, o VGA_drvr coloca o_pixel_y = 480 (V_display). Entao:
--   vblank      : '1' durante todo o retraco vertical (y = 480)
--   frame_start : pulso de 1 clock no inicio do retraco vertical (borda de
--                 subida do vblank: compara com o valor do clock anterior)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sinais_quadro is
    port (
        clk         : in  std_logic;
        y           : in  std_logic_vector(9 downto 0);   -- o_pixel_y do VGA_drvr
        vblank      : out std_logic;
        frame_start : out std_logic
    );
end entity;

architecture rtl of sinais_quadro is
    signal vb, vb_d : std_logic := '0';
begin
    vb <= '1' when unsigned(y) = 480 else '0';

    process (clk)
    begin
        if rising_edge(clk) then
            vb_d <= vb;
        end if;
    end process;

    vblank      <= vb;
    frame_start <= vb and not vb_d;
end architecture;
