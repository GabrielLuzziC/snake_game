# Jogo da Cobrinha (Snake) em FPGA com saída VGA

Trabalho final de **Lógica Reconfigurável (S71)**, Engenharia de Computação, UTFPR Curitiba.
Professor: Carlos Raimundo Erig Lima. Alunos: Gabriel Luzzi Correa e Wesley dos Santos Leite.

O jogo da cobrinha roda na placa **Terasic DE10-Lite** (Intel MAX 10, 10M50DAF484C7G). A imagem
sai em VGA 640×480 a 60 Hz e o jogador usa os botões do **Joystick Shield V1** para Arduino.

O top-level é um **esquemático (`snake_game.bdf`)** que segue o diagrama de blocos da proposta.
Cada bloco é um arquivo VHDL com o seu símbolo (`.bsf`), e o bloco "Lógica do jogo" é outro
esquemático (`logica_jogo.bdf`). O único IP do Quartus é a PLL. As memórias da grade e da fila são
inferidas a partir do VHDL.

---

## 1. O que é preciso

| Item | Versão usada |
|---|---|
| Quartus Prime Lite | 18.1.0 (build 625) |
| ModelSim-Intel FPGA Starter Edition | 10.5b (vem com o Quartus 18.1) |
| Placa | DE10-Lite + cabo USB-Blaster |
| Monitor | Qualquer monitor VGA que aceite 640×480 a 60 Hz |
| Entrada | Joystick Shield V1 (Funduino) encaixado no conector Arduino |

> ⚠️ **Antes de encaixar o shield**, coloque a chave de alimentação dele em **3,3 V**. Os pinos da
> MAX 10 são de 3,3 V e não aceitam 5 V.

---

## 2. Sintetizar e gravar

### Pela interface do Quartus
1. Abra `snake_game.qpf`.
2. *Processing → Start Compilation* (cerca de 1 minuto).
3. *Tools → Programmer*, selecione o USB-Blaster e grave `output_files/snake_game.sof`.

### Pela linha de comando (PowerShell, na pasta `snake_game`)
```powershell
C:\intelFPGA_lite\18.1\quartus\bin64\quartus_sh.exe --flow compile snake_game
```
```powershell
C:\intelFPGA_lite\18.1\quartus\bin64\quartus_pgm.exe -m jtag -o "p;output_files/snake_game.sof"
```

O `.sof` é gravado na memória volátil da FPGA e some quando a placa é desligada. Para o jogo
continuar na placa depois de desligar, grave o `output_files/snake_game.pof` na flash interna.

---

## 3. Como jogar

| Controle | Função |
|---|---|
| Botões **A / B / C / D** do shield (D2–D5) | Cima / direita / baixo / esquerda |
| **Apertar o joystick (K, D8)** ou **KEY1** | Iniciar o jogo; depois do game over, reiniciar |
| **KEY0** | Reset geral |
| **SW1–SW0** | Velocidade: `00` = 6, `01` = 7,5, `10` = 10, `11` = 15 passos/s |

| Indicador | Significado |
|---|---|
| HEX2–HEX0 | Pontuação, em decimal (BCD) |
| HEX5 | Direção atual: `u` cima, `r` direita, `d` baixo, `L` esquerda |
| LEDR6–LEDR0 | Botões A, B, C, D, E, F, K (acende enquanto apertado) |
| LEDR7 / LEDR8 | Estado INICIO / GAME_OVER |
| LEDR9 | PLL travada |
| Fundo da tela | Azulado = INICIO, cinza = JOGANDO, vermelho-escuro = GAME_OVER |

O jogo começa parado, com a cobra de 3 segmentos no meio da tela e uma comida. **O start é
apertar o joystick (K) ou o KEY1.** A cobra anda sozinha. Cada comida soma 1 ponto e 1
segmento. O jogo termina quando a cobra bate na borda ou no próprio corpo. Um comando para o
lado oposto ao movimento (inversão de 180°) é ignorado.

---

## 4. Arquitetura

### Esquemático do top-level (`snake_game.bdf`)

```
                      ┌─────────────── Clock e reset ───────────────┐
 MAX10_CLK1_50 ─────► │ pll_sys ──clk_pix, pll_locked──► reset_sync │──► clk_pix, rst
 KEY[0] ────────────► └─────────────────────────────────────────────┘
                      ┌──────────── Entradas do jogador ─────────────┐
 ARDUINO_IO[8..2] ──► │ sincronizador_botoes ──dir_pulsos──► decod_direcao ──► dir_pedida, dir_novo
 KEY[1] ────────────► │        └──► start, bot_nivel                  │
 SW[1..0] ──────────► │ gerador_tick ◄── frame_start   ──► tick       │
                      └──────────────────────────────────────────────┘
                      ┌──────────── logica_jogo (logica_jogo.bdf) ─────────────┐
 start, dir_*, tick ─►│ fsm_jogo ◄──► corpo_cobra (grade 2048×2 + fila)        │──► vid_val, estado,
 vblank, vid_pos ────►│    ▲  ▲──── detector_colisao     lfsr     pontuacao_bcd │    dir_atual, pontos
                      └────────────────────────────────────────────────────────┘
                      ┌──────────────────── Vídeo ────────────────────┐
                      │ vga_sync ──x, y, video_on──► renderizador     │──► VGA_R/G/B, VGA_HS/VS
                      │    └──vblank, frame_start                     │
                      └───────────────────────────────────────────────┘
 pontos ──► hex7seg ×3 ──► HEX2..HEX0        indicadores ──► LEDR, HEX5 (direção), HEX4/HEX3
```

No esquemático, os blocos são ligados por **fios com nome** (por exemplo, `clk_pix`, `rst`,
`estado[1..0]`): fios com o mesmo nome estão ligados. Os pinos da placa usam os nomes do
`.qsf` (`KEY[1..0]`, `SW[9..0]`, `ARDUINO_IO[8..2]`, `HEX0[7..0]`, ...).

### Blocos

| Arquivo | Bloco | Função |
|---|---|---|
| `snake_game.bdf` | **top-level** | Esquemático: liga todos os blocos aos pinos da DE10-Lite |
| `logica_jogo.bdf` | Lógica do jogo | Esquemático: FSM, corpo, colisão, LFSR e pontuação |
| `pll_sys.vhd` | PLL | IP ALTPLL: 50 → 25 MHz (a saída de 10 MHz não é usada) |
| `reset_sync.vhd` | Gerador de reset | Reset por KEY0 ou PLL destravada, liberado em sincronia com `clk_pix` |
| `sincronizador_botoes.vhd` | Sincronizador | Condiciona os 7 botões do shield e o KEY1 (usa `debounce.vhd`) |
| `debounce.vhd` | (sub-bloco) | Sincronizador de 2 FF, debounce de 10 ms, um pulso por aperto |
| `decod_direcao.vhd` | Decodificador de direção | Guarda a direção do último botão apertado |
| `gerador_tick.vhd` | Divisor (enable) | `tick_jogo` a cada N quadros (N pelas chaves SW1–SW0), no início do retraço |
| `fsm_jogo.vhd` | FSM do jogo | INICIO / JOGANDO / GAME_OVER (dois processos: registradores + próximo estado) |
| `corpo_cobra.vhd` | Corpo e comida | Grade de ocupação (RAM de porta dupla) e fila circular dos segmentos |
| `detector_colisao.vhd` | Detector de colisão | Próxima posição da cabeça; borda, corpo e comida |
| `lfsr.vhd` | LFSR | 16 bits, período máximo (65535) |
| `pontuacao_bcd.vhd` | Pontuação BCD | Contador de 000 a 999 |
| `vga_sync.vhd` | Gerador VGA | HSYNC/VSYNC, contadores x/y, `vblank` e `frame_start` |
| `renderizador.vhd` | Renderizador | Conteúdo da grade → cor do pixel (latência de 2 clocks) |
| `hex7seg.vhd` | Displays | Decodificador BCD para 7 segmentos |
| `indicadores.vhd` | Indicadores | LEDs (botões, estado, PLL) e letra da direção no HEX5 |
| `snake_pkg.vhd` | – | Constantes usadas dentro dos blocos (grade 40×30, códigos de direção, célula e estado) |

Todas as portas dos blocos são `std_logic` ou `std_logic_vector`, para que o Quartus gere os
símbolos. Os barramentos seguem estes códigos (definidos em `snake_pkg.vhd`):

| Barramento | Bits | Código |
|---|---|---|
| posição de célula (`vid_pos`, `cabeca`, ...) | 11 | `linha(4..0) & coluna(5..0)` |
| conteúdo da célula (`vid_val`, ...) | 2 | `00` vazia, `01` corpo, `10` cabeça, `11` comida |
| direção (`dir_pedida`, `dir_atual`) | 2 | `00` cima, `01` direita, `10` baixo, `11` esquerda |
| estado do jogo (`estado`) | 2 | `00` INICIO, `01` JOGANDO, `10` GAME_OVER |

### Alterar um bloco

1. Edite o `.vhd` do bloco.
2. Se mudou alguma porta: com o `.vhd` aberto, *File → Create/Update → Create Symbol Files for
   Current File*. Depois, no `.bdf`, clique com o botão direito no bloco → *Update Symbol or Block*.
3. Se mudou uma porta do `logica_jogo.bdf`: com ele aberto, *File → Create/Update → Create Symbol
   Files for Current File* e atualize o bloco `logica_jogo` no `snake_game.bdf`.

**Principais decisões de projeto**
- **Um único domínio de clock (25 MHz).** O jogo avança por um *enable* (`tick_jogo`), e não por um
  clock mais lento. Assim não há cruzamento de domínios de clock.
- **Grade de ocupação em RAM de porta dupla**, com 2 bits por célula (vazia, corpo, cabeça ou
  comida). O renderizador e a colisão leem a célula diretamente, sem percorrer a cobra. O endereço é
  `linha & coluna` (11 bits), o que evita multiplicar por 40.
- **Fila circular** com as coordenadas dos segmentos, só para saber qual célula a cauda deixa a
  cada passo. A cauda é apagada antes de a cabeça nova ser escrita, então a cobra pode entrar na
  célula que a própria cauda está deixando.
- **Sem tearing.** A grade só é escrita com `vblank = '1'`. Cada passo (cerca de 10 clocks) e o
  reinício (cerca de 2050 clocks) começam no primeiro clock do retraço vertical, que dura 36 000
  clocks.
- **Comida nunca sobre a cobra.** A FSM pega x e y do LFSR, descarta posições fora da grade, lê a
  célula e só aceita se estiver vazia; senão tenta o próximo valor do LFSR.

**Diferença em relação à proposta:** a proposta previa o joystick analógico, lido pelo ADC
interno. A versão final usa os **botões digitais** do mesmo shield, com debounce. Por isso não há
IP de ADC nem clock de 10 MHz, e o decodificador de direção não precisa de zona morta nem de
histerese.

---

## 5. Simulação

Todos os testbenches conferem os próprios resultados e terminam com `APROVADO` ou `REPROVADO`.

Os esquemáticos entram na simulação pelo VHDL que o Quartus gera a partir deles (*File →
Create/Update → Create HDL Design File from Current File*). O `rodar_testes.ps1` faz essa
conversão sozinho antes de simular e grava o resultado em `sim/gerado/`. Assim, o `tb_logica_jogo`
e o `tb_sistema` testam o próprio esquemático, e não uma cópia em VHDL.

Para rodar todos de uma vez, na pasta `sim`:
```powershell
.\rodar_testes.ps1
```
Para rodar tudo menos o `tb_sistema`, que é lento:
```powershell
.\rodar_testes.ps1 -Rapido
```
Para rodar um só (no ModelSim, dentro da pasta `sim`: `do run_tb.do tb_nome`). Se algum `.bdf`
mudou, rode antes `.\rodar_testes.ps1 -SoGerar`:
```powershell
C:\intelFPGA_lite\18.1\modelsim_ase\win32aloem\vsim.exe -c -do "do run_tb.do tb_corpo_cobra; quit -f"
```

| Testbench | O que verifica |
|---|---|
| `tb_vga_sync` | 3 quadros: período e largura de HSYNC/VSYNC (800×525), porches, 640×480 pixels visíveis, `frame_start` em (0,480) |
| `tb_debounce` | Repique, glitch curto, aperto longo (1 pulso só), soltar sem pulso, dois botões ao mesmo tempo |
| `tb_decod_direcao` | As 4 direções, direção mantida sem aperto, prioridade em aperto simultâneo, reset |
| `tb_lfsr` | Nunca vai para o estado nulo, período 65535, as 1200 células podem ser sorteadas |
| `tb_pontuacao_bcd` | Conta de 0 a 120 (incluindo 99→100), zera, satura em 999 |
| `tb_detector_colisao` | As 4 direções, as 4 bordas e os cantos, corpo, célula da cauda, comida |
| `tb_corpo_cobra` | Reinício, mover, crescer, cabeça entrando na célula da cauda, 2100 passos dando a volta na fila |
| `tb_logica_jogo` | Bloco `logica_jogo.bdf`: jogo inteiro contra um modelo de referência: reversão ignorada, 5 comidas, autocolisão, borda, reinício, sorteio da comida dirigido, nenhuma escrita fora do retraço |
| `tb_sistema` | Top-level `snake_game.bdf` completo com a temporização VGA real. Aperta os botões e confere LEDs, displays e a **imagem VGA** capturada: INICIO → JOGANDO → GAME_OVER → INICIO |

> O `tb_sistema` é lento (vários minutos), porque simula a temporização VGA real e o projeto
> completo passa do tamanho recomendado para a edição gratuita do ModelSim.

---

## 6. Resultados de síntese (Quartus 18.1, 10M50DAF484C7G)

| Recurso | Uso |
|---|---|
| Elementos lógicos | 710 / 49 760 (1 %) |
| Registradores | 363 |
| Bits de memória | 26 624 (grade 2048×2 + fila 2048×11), em 4 blocos M9K |
| PLLs | 1 / 4 |
| Pinos | 92 / 360 |
| Fmax (clk_pix) | 120 MHz (necessário: 25 MHz) |

---

## 7. Estrutura de pastas

```
snake_game/
├── snake_game.qpf / .qsf / .sdc   projeto Quartus, pinos e restrições de timing
├── snake_game.bdf                 top-level (esquemático)
├── logica_jogo.bdf / .bsf         bloco "Lógica do jogo" (esquemático) e seu símbolo
├── *.vhd / *.bsf                  blocos em VHDL e seus símbolos; pll_sys.vhd é o IP da PLL
├── sim/     tb_*.vhd              testbenches, run_tb.do, rodar_testes.ps1
│   └── gerado/                    VHDL gerado dos esquemáticos (recriado pelo rodar_testes.ps1)
├── extras/  video_teste.vhd       padrões de vídeo da etapa 1 (teste de placa), fora da compilação
└── output_files/                  snake_game.sof / .pof (gerados pela compilação)
```
