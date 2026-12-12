# Instala a skill respostas-estruturadas desta pasta no Claude Code e, se ele existir, no Codex.
# Uso: powershell -NoProfile -ExecutionPolicy Bypass -File instalar.ps1 [-Destino <pasta das skills do Claude>] [-DestinoCodex <pasta>] [-SemCodex] [-Completo]
#      Roda no Windows PowerShell 5.1 (o que vem no Windows) e no PowerShell 7: instalar nao depende do pwsh.
# - Copia a pasta para <skills>\respostas-estruturadas. Uma versao anterior vai para %LOCALAPPDATA%\respostas-estruturadas\anteriores,
#   e o registro de uso da cota do Gemini dela continua na nova.
# - Desbloqueia os scripts (o Windows marca o que veio da internet, e o PowerShell recusaria rodar).
# - Nao mexe em pasta que seja atalho (link) para outro lugar: e de outro kit, e o script para.
# - Sem opcao, so instala.
# - -Preparar e o do agente (PRIMEIRO-USO.md), sem perguntar nada: instala, poe o PowerShell 7 pela Microsoft Store se faltar,
#   confere tudo (conferir.ps1 -TestarChave) e, se falta a chave, abre a pagina do Google e a janela onde a pessoa cola
#   (guardar-chave.ps1 -AbrirPagina). A ultima linha e PRONTO (sai 0), CHAVE: ... (a janela espera a pessoa; sai 2) ou
#   FALTA: ... (sai 1), e a linha PROXIMO: traz o comando seguinte.
# - -Completo e o que o INSTALAR.cmd chama (dois cliques, sem terminal nem agente), numa janela em que a pessoa responde:
#   instala a skill, o PowerShell 7 se faltar (pela Microsoft Store, sem administrador), pede a chave do Gemini ali mesmo,
#   confere tudo e faz o video de boas-vindas. Pergunta antes de cada passo (Enter = sim). Sem teclado (num agente),
#   recusa e sai com 4.
param(
    [string] $Destino = (Join-Path $HOME '.claude\skills'),
    [string] $DestinoCodex = (Join-Path $HOME '.codex\skills'),
    [switch] $SemCodex,
    [switch] $Completo,
    [switch] $Preparar,
    [string] $Conversa   # com -Preparar: a pasta da conversa do agente, para o comando do video sair pronto
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch { }
if ($Completo -and [Console]::IsInputRedirected) {
    'FALHOU: -Completo pergunta coisas a pessoa: e para a janela do INSTALAR.cmd (dois cliques). Num agente, rode sem -Completo e siga o PRIMEIRO-USO.md.'
    exit 4
}
$origem = $PSScriptRoot
$nome = 'respostas-estruturadas'

function Passo([string] $t) { Write-Host ''; Write-Host "  $t" -ForegroundColor Cyan }
function Diz([string] $t, [string] $cor = 'Gray') { Write-Host "  $t" -ForegroundColor $cor }
function Sim([string] $p) {
    $r = Read-Host "  $p [S/n]"
    if ($null -eq $r) { return $false }   # sem teclado: nunca vale como sim
    return ($r.Trim() -notmatch '^(n|nao)')
}
# O pwsh da Microsoft Store aparece em WindowsApps (ja no PATH do usuario) assim que instala; o do MSI, em Arquivos de Programas.
function Achar-Pwsh {
    $c = Get-Command pwsh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Path }
    foreach ($p in (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe'), (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe')) {
        if ($p -and (Test-Path -LiteralPath $p)) { return $p }
    }
    return $null
}

if ($Completo) {
    $Host.UI.RawUI.WindowTitle = 'Instalar a skill respostas-estruturadas'
    Write-Host ''
    Write-Host '  Instalar a skill respostas-estruturadas' -ForegroundColor Cyan
    Diz 'Uns 10 minutos. Nada e pago. Antes de cada passo eu pergunto: Enter responde sim.'
    Passo '1 de 4. Copiar a skill para o Claude Code'
}

foreach ($f in 'SKILL.md', 'publicar.ps1', 'audio\GeminiAudio.psm1', 'video\gerar_video.ps1') {
    if (-not (Test-Path -LiteralPath (Join-Path $origem $f))) { "FALHOU: esta pasta nao e o pacote da skill (falta $f)."; exit 1 }
}
Get-ChildItem -LiteralPath $origem -Recurse -File | Unblock-File

$alvos = @(@{ App = 'Claude Code'; Pasta = $Destino })
$codexBase = Split-Path $DestinoCodex
if (-not $SemCodex -and (Test-Path -LiteralPath $codexBase)) { $alvos += @{ App = 'Codex'; Pasta = $DestinoCodex } }

$feitos = @()
foreach ($a in $alvos) {
    $dest = Join-Path $a.Pasta $nome
    if ([IO.Path]::GetFullPath($dest).TrimEnd('\') -eq [IO.Path]::GetFullPath($origem).TrimEnd('\')) { $feitos += "$($a.App): ja roda desta pasta"; continue }
    New-Item -ItemType Directory -Force -Path $a.Pasta | Out-Null
    # copia primeiro para uma pasta ao lado: se a copia falhar, a versao instalada continua inteira
    $nova = Join-Path $a.Pasta ".$nome-nova"
    if (Test-Path -LiteralPath $nova) { Remove-Item -LiteralPath $nova -Recurse -Force }
    Copy-Item -LiteralPath $origem -Destination $nova -Recurse
    $uso = $null
    if (Test-Path -LiteralPath $dest) {
        $item = Get-Item -LiteralPath $dest -Force
        if ($item.LinkType -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Remove-Item -LiteralPath $nova -Recurse -Force
            "FALHOU: $dest e um atalho para $($item.Target) (outra instalacao, de um kit). Nao substituo. Use -Destino para outra pasta ou apague o atalho a mao."
            exit 3
        }
        $guardar = Join-Path $env:LOCALAPPDATA "$nome\anteriores\$($a.App -replace ' ', '')-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        New-Item -ItemType Directory -Force -Path (Split-Path $guardar) | Out-Null
        Move-Item -LiteralPath $dest -Destination $guardar
        $u = Join-Path $guardar 'audio\uso-gemini.jsonl'
        if (Test-Path -LiteralPath $u) { $uso = $u }
        $feitos += "$($a.App): a versao anterior foi guardada em $guardar"
    }
    Move-Item -LiteralPath $nova -Destination $dest
    if ($uso) { Copy-Item -LiteralPath $uso -Destination (Join-Path $dest 'audio\uso-gemini.jsonl') -Force }
    Get-ChildItem -LiteralPath $dest -Recurse -File | Unblock-File
    $feitos += "$($a.App): instalada em $dest"
}

$versao = if (Test-Path -LiteralPath (Join-Path $origem 'VERSAO.txt')) { (Get-Content -LiteralPath (Join-Path $origem 'VERSAO.txt') -Encoding utf8 | Select-Object -First 1) } else { 'sem VERSAO.txt' }
if ($Preparar) {
    "OK: $versao"
    $feitos | ForEach-Object { "  $_" }
    $inst = Join-Path $Destino $nome
    $pwshExe = Achar-Pwsh
    if (-not $pwshExe -and (Get-Command winget -ErrorAction SilentlyContinue)) {
        'PowerShell 7: faltava; instalando pela Microsoft Store (sem administrador)...'
        try { & winget install --id 9MZ1SNWT0N5D --source msstore --accept-package-agreements --accept-source-agreements | Out-Null; "  winget saiu com $LASTEXITCODE" } catch { "  winget: $($_.Exception.Message)" }
        $pwshExe = Achar-Pwsh
    }
    if ($pwshExe) { "PWSH: $pwshExe" }
    elseif (-not (Get-Command winget -ErrorAction SilentlyContinue)) { 'PowerShell 7: falta, e este Windows nao tem o winget para instalar sozinho (a pessoa pede a TI o "PowerShell 7").' }
    else { 'PowerShell 7: falta; o winget nao conseguiu instalar pela Microsoft Store (loja bloqueada?).' }
    "SKILL: $inst\SKILL.md (o primeiro uso e nesta mesma conversa: leia e siga; a skill so entra na lista do / numa conversa nova)"
    $conf =@(& (Join-Path $inst 'conferir.ps1') -TestarChave)
    $conf | Where-Object { $_ -notmatch '^(PRONTO|FALTA:)' }
    $fim = if ($conf.Count) { [string]$conf[-1] } else { 'FALTA: conferir' }
    $faltas = @(if ($fim -match '^FALTA: (.+)$') { $Matches[1] -split ',\s*' })
    $saida = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Respostas estruturadas\Boas-vindas'
    $comConversa = ''
    if ($Conversa) { $comConversa = ' -Conversa "' + $Conversa + '"' }
    $semVideo = 'se a pessoa pediu a skill para uma tarefa, faca a tarefa pelo SKILL.md, nesta conversa, sem o video'
    $video = "& `"$pwshExe`" -NoProfile -ExecutionPolicy Bypass -File `"$inst\publicar.ps1`" -Roteiro `"$inst\primeiro-uso.roteiro.json`" -Saida `"$saida`"$comConversa"
    if ('chave' -in $faltas) {
        # a chave falta ou o Google recusou: abre a pagina e a janela agora, e volta na hora (a pessoa cola com calma)
        & (Join-Path $inst 'guardar-chave.ps1') -AbrirPagina
        $resto = @($faltas | Where-Object { $_ -ne 'chave' })
        if (-not $resto.Count) {
            "PROXIMO: depois de mandar a MENSAGEM PARA A PESSOA, ja, em segundo plano: powershell -NoProfile -ExecutionPolicy Bypass -File `"$inst\guardar-chave.ps1`" -Status -Esperar 540 (volta assim que a pessoa colar); com OK: $semVideo; se nao, o video de boas-vindas: $video"
            'CHAVE: a pagina do Google e a janela "Guardar a chave do Gemini" abriram. Mande AGORA a MENSAGEM PARA A PESSOA acima, antes de esperar: ela precisa saber o que fazer.'
            exit 2
        }
        "FALTA: $($resto -join ', ') (e a chave: a janela ja esta aberta; mande a MENSAGEM PARA A PESSOA acima)"
        exit 1
    }
    if ($faltas.Count) { $fim; exit 1 }
    "PROXIMO: $semVideo; se nao, o video de boas-vindas: $video"
    'PRONTO'
    exit 0
}
if (-not $Completo) {
    "OK: $versao"
    $feitos | ForEach-Object { "  $_" }
    'Proximo passo: rodar o conferir.ps1 da pasta instalada (ve o que falta, como a chave do Gemini).'
    'A skill aparece no Claude Code numa conversa nova (/respostas-estruturadas); no Codex, como $respostas-estruturadas.'
    exit 0
}

# ---- daqui para baixo, so no -Completo: a pessoa na janela, sem agente
Diz "Pronto: $versao" Green
$feitos | ForEach-Object { Diz $_ }
$inst = Join-Path $Destino $nome

Passo '2 de 4. PowerShell 7 (o programa que roda a skill)'
$pwshExe = Achar-Pwsh
if ($pwshExe) { Diz 'Ja esta instalado.' Green }
else {
    Diz 'Falta o PowerShell 7, um programa gratis da Microsoft. Ele vem da Microsoft Store e nao pede administrador.'
    if (Sim 'Instalar agora?') {
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            Diz 'Instalando pela Microsoft Store (um ou dois minutos)...'
            try { & winget install --id 9MZ1SNWT0N5D --source msstore --accept-package-agreements --accept-source-agreements | Out-Host } catch { Diz "O winget nao conseguiu: $($_.Exception.Message)" Yellow }
            $pwshExe = Achar-Pwsh
        }
        if (-not $pwshExe) {
            Diz 'Vou abrir a pagina do PowerShell na Microsoft Store: clique em "Obter" (ou "Instalar") e espere terminar.' Yellow
            try { Start-Process 'ms-windows-store://pdp/?ProductId=9MZ1SNWT0N5D' } catch { Diz 'Nao consegui abrir a loja.' Yellow }
            [void](Read-Host '  Quando terminar, aperte Enter aqui')
            $pwshExe = Achar-Pwsh
        }
    }
    if ($pwshExe) { Diz 'PowerShell 7 instalado.' Green }
    else { Diz 'Sem o PowerShell 7, a skill nao roda. Se a loja for bloqueada no computador da empresa, peca a TI o "PowerShell 7".' Yellow }
}

Passo '3 de 4. A chave gratis do Gemini (a voz)'
$chaveAntes = [bool][Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
if ($chaveAntes) { Diz 'Ja existe uma chave guardada neste computador: o passo 4 confere se ela vale.' Green }
else {
    Diz 'A voz vem do Gemini, do Google. A chave e gratis: qualquer conta Google cria em um minuto (um Gmail serve),'
    Diz 'e a cota gratis da para uns 20 videos por dia. Ela fica so neste computador.'
    if (Sim 'Abrir a pagina do Google para criar a chave?') { & (Join-Path $inst 'guardar-chave.ps1') -Aqui -AbrirPagina }
    else { Diz 'Sem a chave, a skill faz o PDF, mas nao a voz nem o video.' Yellow }
}

Passo '4 de 4. Conferir tudo'
function Conferir {
    $c = @(& (Join-Path $inst 'conferir.ps1') -TestarChave)
    foreach ($l in $c) { if ($l -match '^\[ok\]') { Diz $l Green } elseif ($l -match '^\[falta\]') { Diz $l Yellow } }
    if ($c.Count) { return [string]$c[-1] } else { return 'FALTA: conferir' }
}
$fim = Conferir
# uma chave que ja estava guardada e o Google recusou: o passo 3 a pulou, entao a troca e oferecida aqui
if ($chaveAntes -and $fim -match '^FALTA:.*\bchave\b') {
    Diz 'A chave que ja estava guardada nao valeu.' Yellow
    if (Sim 'Abrir a pagina do Google para colar uma nova?') { & (Join-Path $inst 'guardar-chave.ps1') -Aqui -AbrirPagina; Diz 'Conferindo de novo...'; $fim = Conferir }
}
$pronto = ($fim -eq 'PRONTO')

if ($pronto -and $pwshExe) {
    Passo 'O video de boas-vindas'
    $boas = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Respostas estruturadas\Boas-vindas'
    $ja = @(Get-ChildItem -LiteralPath $boas -Filter *.mp4 -File -ErrorAction SilentlyContinue)
    if ($ja.Count) { Diz "Ja existe, de uma instalacao anterior: $($ja[0].FullName)" Green }
    else {
        Diz 'A propria skill se explica num video de uns 2 minutos, com a voz do Gemini: o que faz, como pedir e os dois niveis.'
        Diz 'Gasta 1 ou 2 pedidos da cota gratis e leva uns 2 minutos para ficar pronto.'
        if (Sim 'Gerar e abrir o video agora?') {
            Diz 'Gerando a voz, os slides e o video. Deixe esta janela aberta...'
            & $pwshExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $inst 'publicar.ps1') -Roteiro (Join-Path $inst 'primeiro-uso.roteiro.json') -Saida $boas | Out-Null
            $res = @(Get-Content -LiteralPath (Join-Path $boas 'resultado.txt') -Encoding UTF8 -ErrorAction SilentlyContinue)
            $mp4 = $res | ForEach-Object { if ($_ -match '^Video: (.+?\.mp4)') { $Matches[1] } } | Select-Object -First 1
            $pdf = $res | ForEach-Object { if ($_ -match '^PDF: (.+?\.pdf)') { $Matches[1] } } | Select-Object -First 1
            if ($mp4 -and (Test-Path -LiteralPath $mp4)) {
                Diz "Pronto! Abrindo o video. Os arquivos (PDF, audio, video e nota) ficaram em $boas" Green
                Start-Process -FilePath $mp4
            }
            else {
                $motivo = @($res | Select-Object -Skip 1 | Where-Object { $_ -match '^(Video|Audio|Erro|Motivo|ALERTA|REFAZER)' })
                Diz "O video nao saiu ($(if ($res.Count) { $res[0] } else { 'sem resultado.txt' }))." Yellow
                $motivo | ForEach-Object { Diz $_ Yellow }
                if ($pdf -and (Test-Path -LiteralPath $pdf)) { Diz 'O PDF saiu: abrindo.'; Start-Process -FilePath $pdf }
                Diz 'A voz e so a do Gemini. Se a cota do dia acabou, ela volta as 5h (horario de Brasilia): de dois cliques' Yellow
                Diz 'no INSTALAR.cmd de novo depois, ou peca o video de boas-vindas ao Claude.' Yellow
            }
        }
    }
}

if ($pronto -and $pwshExe) {
    Passo 'Como pedir daqui em diante'
    Diz 'Abra o app do Claude na aba Code (no Chat ele nao roda programas no seu computador) e, numa conversa nova,'
    Diz 'peca um "output estruturado" de qualquer assunto. Exemplo: "Fechei a spec: me da o checkpoint em output estruturado."'
    Diz 'Para ver mais na tela, com numeros e graficos, diga "modo alto". Os arquivos ficam em Documentos\Respostas estruturadas.'
    if (@($feitos | Where-Object { $_ -like 'Codex*' }).Count) { Diz 'No Codex, chame $respostas-estruturadas.' }
    exit 0
}
Passo 'Ainda nao esta pronto'
Diz 'Falta o que aparece como [falta] acima. Resolvido isso, de dois cliques no INSTALAR.cmd de novo:' Yellow
Diz 'ele instala por cima e pula o que ja esta pronto. Ou peca ajuda ao Claude, na aba Code: "siga o PRIMEIRO-USO da respostas-estruturadas".' Yellow
exit 1
