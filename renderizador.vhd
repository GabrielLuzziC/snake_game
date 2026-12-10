--------------------------------------------------------------------------------
-- renderizador.vhd
-- Converte o conteudo da grade em cor de pixel.
--
-- Pipeline (latencia total = 2 clocks, igual ao ATRASO_SYNC do vga_sync):
--   clock 0 : vid_pos = celula do pixel (x/16, y/16) -> endereco da RAM
--   clock 1 : RAM devolve vid_val; video_on e x,y (bits baixos) atrasados 1
--   clock 2 : cor registrada nas saidas r, g, b
--
-- Cores: fundo (muda com o estado do jogo), corpo verde, cabeca verde-claro
-- (laranja no game over), comida vermelha. Cada segmento tem 1 pixel de
-- espaco na borda superior/esquerda, para a cobra parecer feita de blocos.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.snake_pkg.all;

entity renderizador is
    port (
        clk      : in  std_logic;
        x, y     : in  std_logic_vector(9 downto 0);
        video_on : in  std_logic;
        estado   : in  std_logic_vector(1 downto 0);
        vid_pos  : out std_logic_vector(10 downto 0);
        vid_val  : in  std_logic_vector(1 downto 0);
        r, g, b  : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of renderizador is
    signal von_d : std_logic := '0';
    signal px_d, py_d : unsigned(3 downto 0) := (others => '0');  -- pixel dentro da celula
    signal cor_r : std_logic_vector(11 downto 0) := (others => '0');
begin
    vid_pos <= y(8 downto 4) & x(9 downto 4);

    process (clk)
        variable cor, fundo : std_logic_vector(11 downto 0);  -- RRRRGGGGBBBB
        variable espaco, miolo : boolean;
    begin
        if rising_edge(clk) then
            -- estagio 1: acompanha a leitura da RAM
            von_d <= video_on;
            px_d  <= unsigned(x(3 downto 0));
            py_d  <= unsigned(y(3 downto 0));

            -- estagio 2: cor
            case estado is
                when EST_INICIO    => fundo := x"113";
                when EST_GAME_OVER => fundo := x"400";
                when others        => fundo := x"111";   -- JOGANDO
            end case;
            espaco := px_d = 0 or py_d = 0;
            miolo  := px_d >= 3 and px_d <= 13 and py_d >= 3 and py_d <= 13;

            case vid_val is
                when CEL_CORPO =>
                    if espaco then cor := fundo; else cor := x"0B0"; end if;
                when CEL_CABECA =>
                    if espaco then
                        cor := fundo;
                    elsif estado = EST_GAME_OVER then
                        cor := x"F80";
                    else
                        cor := x"9F3";
                    end if;
                when CEL_COMIDA =>
                    if miolo then cor := x"F11"; else cor := fundo; end if;
                when others =>
                    cor := fundo;
            end case;

            if von_d = '0' then
                cor := x"000";
            end if;
            cor_r <= cor;
        end if;
    end process;

    r <= cor_r(11 downto 8);
    g <= cor_r(7 downto 4);
    b <= cor_r(3 downto 0);
end architecture;
