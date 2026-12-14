# Uso (no ModelSim, pasta sim):   do run_tb.do tb_sincronismo_vga
# Linha de comando:               vsim -c -do "do run_tb.do tb_sincronismo_vga; quit -f"
#
# Os esquematicos (.bdf) entram na simulacao pelo
# VHDL que o Quartus gera a partir deles, em sim/gerado/. O rodar_testes.ps1
# gera esses arquivos de novo antes de rodar; se rodar este script sozinho
# depois de mudar um .bdf, rode antes:  .\rodar_testes.ps1 -SoGerar
#
# Ordem: dependencias primeiro. Acrescente aqui cada modulo novo.
set tb $1
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -2008 -quiet ../pll_sys.vhd
vcom -2008 -quiet ../snake_pkg.vhd
vcom -2008 -quiet ../reset_sync.vhd
vcom -2008 -quiet ../debounce.vhd
vcom -2008 -quiet ../decod_direcao.vhd
vcom -2008 -quiet ../gerador_tick.vhd
vcom -2008 -quiet ../lfsr.vhd
vcom -2008 -quiet ../pontuacao_bcd.vhd
vcom -2008 -quiet ../detector_colisao.vhd
vcom -2008 -quiet ../corpo_cobra.vhd
vcom -2008 -quiet ../controle_jogo.vhd
vcom -2008 -quiet ../dados_jogo.vhd
vcom -2008 -quiet ../VGA_drvr.vhd
vcom -2008 -quiet ../sinais_quadro.vhd
vcom -2008 -quiet ../renderizador.vhd
vcom -2008 -quiet ../hex7seg.vhd
vcom -2008 -quiet ../indicadores.vhd
vcom -2008 -quiet gerado/sincronizador_botoes.vhd
vcom -2008 -quiet gerado/sincronismo_vga.vhd
vcom -2008 -quiet gerado/logica_jogo.vhd
vcom -2008 -quiet gerado/snake_game.vhd
vcom -2008 -quiet $tb.vhd

vsim -quiet work.$tb
run -all
