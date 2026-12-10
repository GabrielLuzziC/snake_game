--------------------------------------------------------------------------------
-- video_teste.vhd
-- Padroes de teste de video (teste de hardware "Imagem VGA" da proposta).
-- Fica no lugar do renderizador ate a logica do jogo existir.
--
--   padrao = "00" : tela de cor solida (azul)
--   padrao = "01" : quadrado de 16x16 na celula (quad_x, quad_y) da grade
--   padrao = "10" : grade 40x30 de celulas 16x16, com moldura nas bordas
--   padrao = "11" : barras de cor
--
-- A cor e registrada (1 clock), alinhada com HSYNC/VSYNC do vga_sync.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity video_teste is
    port (
        clk      : in  std_logic;
        padrao   : in  std_logic_vector(1 downto 0);
        x, y     : in  unsigned(9 downto 0);
        quad_x   : in  unsigned(5 downto 0);  -- coluna 0..39
        quad_y   : in  unsigned(4 downto 0);  -- linha 0..29
        video_on : in  std_logic;
        r, g, b  : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of video_teste is
    -- celula da grade (16x16 pixels): coluna 0..39, linha 0..29
    signal cel_x  : unsigned(5 downto 0);
    signal cel_y  : unsigned(4 downto 0);
    signal r_r, g_r, b_r : std_logic_vector(3 downto 0) := (others => '0');
begin
    cel_x <= x(9 downto 4);
    cel_y <= y(8 downto 4);

    process (clk)
        variable cor : std_logic_vector(11 downto 0);  -- RRRRGGGGBBBB
    begin
        if rising_edge(clk) then
            cor := x"000";
            case padrao is
                when "00" =>
                    cor := x"00F";
                when "01" =>
                    if cel_x = quad_x and cel_y = quad_y then
                        cor := x"0F0";
                    else
                        cor := x"111";
                    end if;
                when "10" =>
                    if cel_x = 0 or cel_x = 39 or cel_y = 0 or cel_y = 29 then
                        cor := x"844";                          -- moldura (borda do campo)
                    elsif x(3 downto 0) = "0000" or y(3 downto 0) = "0000" then
                        cor := x"333";                          -- linhas da grade
                    else
                        cor := x"000";
                    end if;
                when others =>
                    case to_integer(x(9 downto 7)) is           -- 5 barras de 128 px
                        when 0      => cor := x"F00";
                        when 1      => cor := x"0F0";
                        when 2      => cor := x"00F";
                        when 3      => cor := x"FF0";
                        when others => cor := x"FFF";
                    end case;
            end case;

            if video_on = '0' then
                cor := x"000";                                  -- apagado fora da area visivel
            end if;

            r_r <= cor(11 downto 8);
            g_r <= cor(7 downto 4);
            b_r <= cor(3 downto 0);
        end if;
    end process;

    r <= r_r;
    g <= g_r;
    b <= b_r;
end architecture;
