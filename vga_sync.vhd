--------------------------------------------------------------------------------
-- vga_sync.vhd
-- Gerador de sincronismo VGA 640x480 @ 60 Hz (clock de pixel de 25 MHz).
--
-- Ordem de cada linha/quadro: area visivel -> front porch -> sync -> back porch
--   Horizontal (clocks): 640 visivel | 16 FP | 96 sync | 48 BP  = 800
--   Vertical   (linhas): 480 visivel | 10 FP |  2 sync | 33 BP  = 525
--
-- Saidas:
--   x, y        : coordenadas do pixel atual (validas quando video_on = '1')
--   video_on    : '1' dentro da area visivel
--   vblank      : '1' durante todo o retraco vertical (y >= 480)
--   frame_start : pulso de 1 clock no inicio do retraco vertical
--                 (primeiro pixel da linha 480). E o instante em que a logica
--                 do jogo pode atualizar o estado sem causar tearing.
--   hsync,vsync : registrados e atrasados ATRASO_SYNC clocks em relacao a x/y,
--                 para sair alinhados com a cor (RGB), que o renderizador
--                 produz com essa mesma latencia (ex.: 2 = leitura da RAM da
--                 grade + registro da cor).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_sync is
    generic (
        H_VISIVEL : natural := 640;
        H_FP      : natural := 16;
        H_SYNC    : natural := 96;
        H_BP      : natural := 48;
        V_VISIVEL : natural := 480;
        V_FP      : natural := 10;
        V_SYNC    : natural := 2;
        V_BP      : natural := 33;
        ATRASO_SYNC : positive := 2   -- latencia do renderizador, em clocks
    );
    port (
        clk         : in  std_logic;  -- 25 MHz
        rst         : in  std_logic;  -- reset sincrono, ativo em '1'
        hsync       : out std_logic;  -- ativo em '0'
        vsync       : out std_logic;  -- ativo em '0'
        x           : out std_logic_vector(9 downto 0);
        y           : out std_logic_vector(9 downto 0);
        video_on    : out std_logic;
        vblank      : out std_logic;
        frame_start : out std_logic
    );
end entity;

architecture rtl of vga_sync is
    constant H_TOTAL : natural := H_VISIVEL + H_FP + H_SYNC + H_BP;  -- 800
    constant V_TOTAL : natural := V_VISIVEL + V_FP + V_SYNC + V_BP;  -- 525

    signal h_cnt : unsigned(9 downto 0) := (others => '0');
    signal v_cnt : unsigned(9 downto 0) := (others => '0');
    signal hs_r  : std_logic_vector(ATRASO_SYNC - 1 downto 0) := (others => '1');
    signal vs_r  : std_logic_vector(ATRASO_SYNC - 1 downto 0) := (others => '1');
begin

    -- Contadores de pixel e de linha
    contadores : process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                h_cnt <= (others => '0');
                v_cnt <= (others => '0');
            elsif h_cnt = H_TOTAL - 1 then
                h_cnt <= (others => '0');
                if v_cnt = V_TOTAL - 1 then
                    v_cnt <= (others => '0');
                else
                    v_cnt <= v_cnt + 1;
                end if;
            else
                h_cnt <= h_cnt + 1;
            end if;
        end if;
    end process;

    -- Pulsos de sincronismo registrados (sem glitches), com linha de atraso
    sincronismo : process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                hs_r <= (others => '1');
                vs_r <= (others => '1');
            else
                for i in ATRASO_SYNC - 1 downto 1 loop
                    hs_r(i) <= hs_r(i - 1);
                    vs_r(i) <= vs_r(i - 1);
                end loop;
                if h_cnt >= H_VISIVEL + H_FP and h_cnt < H_VISIVEL + H_FP + H_SYNC then
                    hs_r(0) <= '0';
                else
                    hs_r(0) <= '1';
                end if;
                if v_cnt >= V_VISIVEL + V_FP and v_cnt < V_VISIVEL + V_FP + V_SYNC then
                    vs_r(0) <= '0';
                else
                    vs_r(0) <= '1';
                end if;
            end if;
        end if;
    end process;

    hsync <= hs_r(ATRASO_SYNC - 1);
    vsync <= vs_r(ATRASO_SYNC - 1);

    x <= std_logic_vector(h_cnt);
    y <= std_logic_vector(v_cnt);

    video_on    <= '1' when h_cnt < H_VISIVEL and v_cnt < V_VISIVEL else '0';
    vblank      <= '1' when v_cnt >= V_VISIVEL else '0';
    frame_start <= '1' when v_cnt = V_VISIVEL and h_cnt = 0 else '0';

end architecture;
