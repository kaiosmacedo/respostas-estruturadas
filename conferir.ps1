# Confere se este computador esta pronto para a skill respostas-estruturadas. So le: nao instala nada e nunca mostra a chave.
# Uso: pwsh -NoProfile -ExecutionPolicy Bypass -File conferir.ps1 [-TestarChave]
#      (sem o PowerShell 7: powershell -NoProfile -ExecutionPolicy Bypass -File conferir.ps1, que diz o que falta; o instalar.ps1 -Completo o chama assim)
#   -TestarChave  pergunta ao Google se a chave vale e quais modelos de voz ela enxerga (nao gasta cota de voz).
# A ultima linha e "PRONTO" ou "FALTA: <itens>", para quem conduz ler sem abrir mais nada.
# Roda no PowerShell 7 e no Windows PowerShell 5.1: e o que diz que falta o 7.
param([switch] $TestarChave)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch { }
$falta = New-Object System.Collections.Generic.List[string]
function Ok([string] $t) { "[ok]    $t" }
function Falta([string] $item, [string] $t) { $falta.Add($item); "[falta] $t" }

if ($env:OS -ne 'Windows_NT') { Falta 'windows' 'Sistema: a skill so roda no Windows (o PDF sai pelo Edge e o video pelo proprio Windows).' }
else { Ok "Windows $([Environment]::OSVersion.Version)" }

if ($PSVersionTable.PSVersion.Major -ge 7) { Ok "PowerShell $($PSVersionTable.PSVersion)" }
elseif (Get-Command pwsh -ErrorAction SilentlyContinue) { Ok 'PowerShell 7 instalado (este diagnostico rodou no 5.1)' }
elseif (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe')) { Ok "PowerShell 7 instalado pela loja, fora do PATH deste processo: use $env:LOCALAPPDATA\Microsoft\WindowsApps\pwsh.exe" }
elseif (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe')) { Ok "PowerShell 7 instalado, fora do PATH deste processo: use $env:ProgramFiles\PowerShell\7\pwsh.exe" }
else { Falta 'powershell7' 'PowerShell 7 (gratis, da Microsoft): nao instalado. O instalar.ps1 desta pasta, sem opcao, instala sozinho, sem administrador.' }

if (Get-Command powershell.exe -ErrorAction SilentlyContinue) { Ok 'Windows PowerShell 5.1 (monta o video)' }
else { Falta 'powershell51' 'Windows PowerShell 5.1 (powershell.exe) nao encontrado: ele vem com o Windows e monta o video.' }

$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
    Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if ($edge) { Ok 'Microsoft Edge (gera o PDF)' } else { Falta 'edge' 'Microsoft Edge nao encontrado: ele gera o PDF. Rode: winget install --id Microsoft.Edge -e --accept-package-agreements --accept-source-agreements (ou a pessoa pede a TI).' }

$instalada = @()
foreach ($par in @(@('Claude Code', (Join-Path $HOME '.claude\skills\respostas-estruturadas')), @('Codex', (Join-Path $HOME '.codex\skills\respostas-estruturadas')))) {
    if (Test-Path -LiteralPath (Join-Path $par[1] 'SKILL.md')) { $instalada += $par[0] }
}
if ($instalada) { Ok "Skill instalada no $($instalada -join ' e no ')" }
else { Falta 'instalar' 'Skill ainda nao instalada: de dois cliques no INSTALAR.cmd do pacote (ou rode o instalar.ps1, sem opcao).' }

# A chave: so diz se existe e se vale. O valor nunca sai daqui. A do usuario vem antes (e a que o guardar-chave troca).
$chave = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
if (-not $chave) { $chave = $env:GEMINI_API_KEY }
if (-not $chave) {
    Falta 'chave' 'Chave do Gemini: ainda nao guardada (variavel GEMINI_API_KEY do usuario). O instalar.ps1 desta pasta, sem opcao, abre a pagina e a janela e traz o passo a passo para a pessoa.'
}
elseif ($chave -match '\s' -or $chave.Length -lt 30) {
    Falta 'chave' 'Chave do Gemini: a guardada nao tem cara de chave (espaco ou curta demais). Rode o guardar-chave.ps1 -AbrirPagina de novo.'
}
elseif (-not $TestarChave) { Ok 'Chave do Gemini guardada (ainda nao conferida: rode com -TestarChave)' }
else {
    $r = $null; $erro = $null; $cod = 0
    try {
        $r = Invoke-RestMethod -Uri 'https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000' -Headers @{ 'x-goog-api-key' = $chave } -TimeoutSec 30
    }
    catch {
        $erro = $_.Exception.Message
        try { $cod = [int]$_.Exception.Response.StatusCode } catch { $cod = 0 }
    }
    if ($cod -in 400, 401, 403) { Falta 'chave' "Chave do Gemini recusada pelo Google (HTTP $cod): crie outra no AI Studio e rode o guardar-chave.ps1 -AbrirPagina." }
    elseif ($erro) { Falta 'rede' "Nao deu para falar com o Google para conferir a chave ($erro). Confira a internet; na rede da empresa, peca a TI para liberar generativelanguage.googleapis.com." }
    else {
        $tts = @($r.models | ForEach-Object { ($_.name -replace '^models/', '') } | Where-Object { $_ -match 'tts' })
        $modulo = Join-Path $PSScriptRoot 'audio\GeminiAudio.psm1'
        $lista = @()
        if (Test-Path -LiteralPath $modulo) { Import-Module $modulo -Force; $lista = @(Get-ModelosTtsReserva) }
        $usaveis = @($lista | Where-Object { $_ -in $tts })
        if ($lista.Count -and -not $usaveis.Count) { Falta 'modelos' "Chave valida, mas nenhum dos modelos de voz da skill aparece para ela ($($lista -join ', ')). Ela enxerga: $($tts -join ', ')" }
        elseif ($lista.Count) { Ok "Chave do Gemini valida: $($usaveis.Count) de $($lista.Count) modelos de voz da skill disponiveis ($($usaveis -join ', '))" }
        else { Ok "Chave do Gemini valida: $($tts.Count) modelos de voz visiveis" }
    }
}

$docs = [Environment]::GetFolderPath('MyDocuments')
if ($docs) { Ok "As entregas vao, por padrao, para $docs\Respostas estruturadas" }

if ($falta.Count) {
    # quem le isto e um agente: o conserto e um comando dele, e nunca um comando para a pessoa copiar (visto em 21/12/2026)
    "PROXIMO: rode voce mesmo o instalar.ps1 desta pasta, sem opcao: ele resolve o que falta e traz a mensagem pronta para a pessoa. Nao mande comando para ela: powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'instalar.ps1')`""
    "FALTA: $((@($falta) | Select-Object -Unique) -join ', ')"
    exit 1
}
'PRONTO'
