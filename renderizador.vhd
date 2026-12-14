--------------------------------------------------------------------------------
-- renderizador.vhd
-- Converte o conteudo da grade em cor de pixel.
--
-- Pipeline (latencia total = 2 clocks; por isso, no sincronismo_vga.bdf, o
-- HSYNC/VSYNC passa por 2 flip-flops antes de sair):
--   clock 0 : vid_pos = celula do pixel (x/16, y/16) -> endereco da RAM
--   clock 1 : RAM devolve vid_val; video_on, x e y atrasados 1 (von_d, x_d, y_d)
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
    signal x_d, y_d : unsigned(9 downto 0) := (others => '0');
    signal cor_r : std_logic_vector(11 downto 0) := (others => '0');
begin
    vid_pos <= y(8 downto 4) & x(9 downto 4);

    process (clk)
        variable cor, fundo : std_logic_vector(11 downto 0);  -- RRRRGGGGBBBB
        variable px, py : unsigned(3 downto 0);
        variable espaco, borda_arena, miolo_comida, canto_comida, brilho : boolean;
    begin
        if rising_edge(clk) then
            -- Estagio 1: acompanha o tempo de leitura da RAM (1 clock de atraso)
            von_d <= video_on;
            x_d   <= unsigned(x);
            y_d   <= unsigned(y);

            -- Coordenadas locais (0 a 15) dentro da celula de 16x16 pixels
            px := x_d(3 downto 0);
            py := y_d(3 downto 0);

            -- Estagio 2: definicao das cores e formas
            case estado is
                when EST_INICIO    => fundo := x"113";
                when EST_GAME_OVER => fundo := x"400";
                when others        => fundo := x"111";   -- JOGANDO
            end case;

            -- Linha fina de 2 pixels delimitando toda a arena (640x480)
            borda_arena := (x_d < 2) or (x_d >= 638) or (y_d < 2) or (y_d >= 478);

            -- Separacao de 1 pixel entre os segmentos da cobra
            espaco := (px = 0) or (py = 0);

            -- Geometria da comida arredondada (quadrado de 10x10 sem os 4 cantos)
            miolo_comida := (px >= 3 and px <= 12) and (py >= 3 and py <= 12);
            canto_comida := ((px = 3 or px = 12) and (py = 3 or py = 12));
            brilho       := (px >= 5 and px <= 6) and (py >= 5 and py <= 6);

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
                    if brilho then
                        cor := x"FFF";   -- Ponto branco de brilho (2x2 pixels)
                    elsif miolo_comida and not canto_comida then
                        cor := x"F11";   -- Corpo vermelho arredondado da fruta
                    else
                        cor := fundo;
                    end if;

                when others =>
                    cor := fundo;
            end case;

            -- Sobrepoe a moldura da tela (exceto se a cobra encostar exatamente nela)
            if borda_arena and (vid_val = CEL_VAZIA) then
                if estado = EST_GAME_OVER then
                    cor := x"F44";       -- Borda vermelha clara no Game Over
                else
                    cor := x"557";       -- Borda cinza-azulada discreta
                end if;
            end if;

            -- Fora da area visivel (blanking), VGA exige preto absoluto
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
