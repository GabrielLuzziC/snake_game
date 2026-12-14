# Roda todos os testbenches no ModelSim (modo texto) e mostra o resultado.
# Uso, dentro da pasta sim:   .\rodar_testes.ps1
#   -Rapido : pula o tb_sistema (sistema completo, leva horas)
#   -SoGerar: so gera o VHDL dos esquematicos (sim/gerado) e sai
#
# Antes de simular, converte os esquematicos (.bdf) em VHDL (o mesmo que
# File > Create/Update > Create HDL Design File from
# Current File, no Quartus). Assim a simulacao usa sempre o esquematico atual.
param([switch]$Rapido, [switch]$SoGerar)
$ErrorActionPreference = 'Continue'
$quartus = 'C:\intelFPGA_lite\18.1\quartus\bin64'
$vsim    = 'C:\intelFPGA_lite\18.1\modelsim_ase\win32aloem\vsim.exe'
Set-Location $PSScriptRoot

# ------------------------------------------------ esquematicos -> VHDL
New-Item -ItemType Directory -Force gerado | Out-Null
Push-Location ..
foreach ($bdf in 'sincronizador_botoes', 'sincronismo_vga', 'logica_jogo', 'snake_game') {
    $saida = & "$quartus\quartus_map.exe" --read_settings_files=on --write_settings_files=off `
        snake_game -c snake_game "--convert_bdf_to_vhdl=$bdf.bdf" 2>&1 | Out-String
    if ($saida -notmatch 'was successful') {
        Write-Host "Falha ao converter $bdf.bdf" -ForegroundColor Red
        Write-Host $saida
        Pop-Location
        exit 1
    }
    Move-Item -Force "$bdf.vhd" "sim\gerado\$bdf.vhd"
}
Pop-Location
Write-Host "Esquematicos convertidos para sim\gerado\" -ForegroundColor Cyan
if ($SoGerar) { exit 0 }

# ------------------------------------------------ testbenches
$tbs = @(
    'tb_sincronismo_vga', 'tb_debounce', 'tb_decod_direcao',
    'tb_lfsr', 'tb_pontuacao_bcd', 'tb_detector_colisao',
    'tb_corpo_cobra', 'tb_logica_jogo'
)
if (-not $Rapido) { $tbs += 'tb_sistema' }   # sistema completo: leva alguns minutos

$falhas = 0
foreach ($tb in $tbs) {
    $saida = & $vsim -c -do "do run_tb.do $tb; quit -f" 2>&1 | Out-String
    if ($saida -match "$tb\: APROVADO") {
        Write-Host ("{0,-22} APROVADO" -f $tb) -ForegroundColor Green
    } else {
        $falhas++
        Write-Host ("{0,-22} REPROVADO" -f $tb) -ForegroundColor Red
        $saida -split "`n" | Where-Object { $_ -match 'ERRO|Error' } | Select-Object -First 10 |
            ForEach-Object { Write-Host "    $_" }
    }
}
Remove-Item -ErrorAction SilentlyContinue transcript
if ($falhas -eq 0) { Write-Host "`nTodos os $($tbs.Count) testbenches aprovados." -ForegroundColor Green }
else { Write-Host "`n$falhas testbench(es) reprovado(s)." -ForegroundColor Red; exit 1 }
