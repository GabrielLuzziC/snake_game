create_clock -name MAX10_CLK1_50 -period 20.000 [get_ports MAX10_CLK1_50]
derive_pll_clocks
derive_clock_uncertainty
# entradas assincronas (botoes/chaves) e saidas lentas: sem exigencia de timing
set_false_path -from [get_ports {KEY[*] SW[*] ARDUINO_IO[*]}]
set_false_path -to   [get_ports {LEDR[*] HEX*}]
