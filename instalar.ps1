# Leva a skill respostas-estruturadas do zero ate pronta para usar: instala no Claude Code (e no Codex, se ele existir) e
# prepara o computador. Nao pede administrador e nao pergunta nada.
# Uso: powershell -NoProfile -ExecutionPolicy Bypass -File instalar.ps1 [-Conversa <pasta desta conversa>]
#      Roda no Windows PowerShell 5.1 (o que vem no Windows) e no PowerShell 7: instalar nao depende do pwsh.
# SEM OPCAO, faz tudo o que a pessoa pediu ao dizer "instala":
#   1. copia a pasta para ~\.claude\skills\respostas-estruturadas (a versao anterior vai para %LOCALAPPDATA%\respostas-estruturadas\anteriores,
#      e o registro de uso da cota dela continua na nova);
#   2. poe o PowerShell 7, da Microsoft, pela Microsoft Store, se faltar (gratis, sem administrador);
#   3. confere tudo (conferir.ps1 -TestarChave: so le);
#   4. se falta a chave gratis da voz, abre a pagina do Google e a janela onde a pessoa cola (guardar-chave.ps1 -AbrirPagina).
#   A saida traz a MENSAGEM PARA A PESSOA, pronta para mandar, e a linha PROXIMO: com o comando seguinte. A ultima linha e PRONTO,
#   CHAVE: ... (a janela espera a pessoa; os dois saem 0) ou FALTA: ... (sai 1).
#   (21/12/2026: sem opcao, ele so copiava. O Claude de uma pessoa leiga rodou assim, e a instalacao parou no meio, sem passo a passo.)
# -SoCopiar    so o item 1, e diz o que ficou faltando. A skill ainda nao fala nem faz video.
# -BoasVindas  faz o video de boas-vindas (1 ou 2 pedidos da cota gratis) e traz a mensagem para mandar junto.
# -Completo    e o que o INSTALAR.cmd chama (dois cliques, sem agente), numa janela em que a pessoa responde: pergunta antes de cada
#              passo (Enter = sim). Sem teclado (num agente), recusa e sai com 4.
# -Preparar    aceito por causa dos guias antigos: e o mesmo que sem opcao.
# Nao mexe em pasta que seja atalho (link) para outro lugar: e de outro kit, e o script para. Desbloqueia os scripts (o Windows
# marca o que veio da internet, e o PowerShell recusaria rodar).
param(
    [string] $Destino = (Join-Path $HOME '.claude\skills'),
    [string] $DestinoCodex = (Join-Path $HOME '.codex\skills'),
    [switch] $SemCodex,
    [switch] $SoCopiar,
    [switch] $BoasVindas,
    [switch] $Completo,
    [switch] $Preparar,
    [string] $Conversa,  # a pasta da conversa do agente: o video vai para la, para tocar na conversa
    [string] $Boas = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Respostas estruturadas\Boas-vindas')   # onde fica o video de boas-vindas
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch { }
if ($Completo -and [Console]::IsInputRedirected) {
    'FALHOU: -Completo pergunta coisas a pessoa: e para a janela do INSTALAR.cmd (dois cliques). Num agente, rode sem -Completo: ele faz tudo e traz as mensagens prontas.'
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

# O video de boas-vindas: usado pelo -BoasVindas (agente) e pelo -Completo (janela). REFAZER = a voz pulou uma tela: tenta mais uma vez.
function Fazer-BoasVindas([string] $pwshExe, [string] $pasta) {
    $extra = @(if ($Conversa) { '-Conversa'; $Conversa })
    $res = @()
    foreach ($vez in 1, 2) {
        & $pwshExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pasta 'publicar.ps1') -Roteiro (Join-Path $pasta 'primeiro-uso.roteiro.json') -Saida $boas @extra | Out-Null
        $res = @(Get-Content -LiteralPath (Join-Path $boas 'resultado.txt') -Encoding UTF8 -ErrorAction SilentlyContinue)
        if (-not $res.Count -or $res[0] -notmatch 'REFAZER') { break }
    }
    return $res
}
if ($BoasVindas) {
    $pwshExe = Achar-Pwsh
    if (-not $pwshExe) { 'FALTA: powershell7 (rode este instalar.ps1 sem opcao)'; exit 1 }
    $res = @(Fazer-BoasVindas $pwshExe $origem)
    if (-not $res.Count) { 'FALHOU: o publicar.ps1 nao deixou o resultado.txt.'; exit 1 }
    $res
    $saiu = ($res[0] -match 'RESULT: OK') -and @($res | Where-Object { $_ -match '^Video: .+\.mp4' }).Count
    if ($saiu) { 'PROXIMO: mostre na conversa o video e o PDF da linha "Para a conversa:" (com a ferramenta de mandar arquivo, se houver; sem ela, abra os dois com Start-Process) e mande a mensagem abaixo.' }
    $passo = if ($saiu) { 'Passo 4' } else { 'Passo 4, se falhar' }
    & (Join-Path $origem 'guardar-chave.ps1') -Mensagem -Passo $passo | ForEach-Object { $_.Replace('<pasta>', $boas) }
    if ($saiu) { exit 0 }; exit 1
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
$inst = Join-Path $Destino $nome
if (-not $Completo) {
    "OK: $versao"
    $feitos | ForEach-Object { "  $_" }
    'COMO FALAR: a pessoa pode nunca ter usado isto. Na conversa, sem comando, caminho nem termo tecnico; mande as mensagens prontas como estao. O guia inteiro: PRIMEIRO-USO.md.'
    $comConversa = ''
    if ($Conversa) { $comConversa = ' -Conversa "' + $Conversa + '"' }
    $ps = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + $inst
    $proxVideo = 'se a pessoa pediu a skill para uma tarefa, faca a tarefa pelo SKILL.md, nesta conversa; se nao, o video de boas-vindas, ja e em segundo plano, sem perguntar: ' + $ps + '\instalar.ps1" -BoasVindas' + $comConversa

    if ($SoCopiar) {
        $conf = @(& (Join-Path $inst 'conferir.ps1'))
        $conf | Where-Object { $_ -like '`[falta`]*' }
        if ("$($conf[-1])" -eq 'PRONTO') { "PROXIMO: $proxVideo"; 'PRONTO'; exit 0 }
        & (Join-Path $inst 'guardar-chave.ps1') -Mensagem -Passo 'Quando a skill foi copiada'
        "PROXIMO: com o sim dela, este comando faz todo o resto e traz a mensagem seguinte: $ps\instalar.ps1`"$comConversa"
        'FALTA: preparar (a skill foi so copiada; ainda nao fala nem faz video)'
        exit 0
    }

    $pwshExe = Achar-Pwsh
    if (-not $pwshExe -and (Get-Command winget -ErrorAction SilentlyContinue)) {
        'PowerShell 7: faltava; instalando pela Microsoft Store (sem administrador)...'
        try { & winget install --id 9MZ1SNWT0N5D --source msstore --accept-package-agreements --accept-source-agreements | Out-Null; "  winget saiu com $LASTEXITCODE" } catch { "  winget: $($_.Exception.Message)" }
        $pwshExe = Achar-Pwsh
    }
    if ($pwshExe) { "PWSH: $pwshExe" }
    "SKILL: $inst\SKILL.md (o primeiro uso e nesta mesma conversa: leia e siga; a skill so entra na lista do / numa conversa nova)"
    $conf = @(& (Join-Path $inst 'conferir.ps1') -TestarChave)
    $conf | Where-Object { $_ -notmatch '^(PRONTO|FALTA:|PROXIMO:)' }
    $fim = if ($conf.Count) { [string]$conf[-1] } else { 'FALTA: conferir' }
    $faltas = @(if ($fim -match '^FALTA: (.+)$') { $Matches[1] -split ',\s*' })
    if ('powershell7' -in $faltas) {
        # sem ele nada roda, entao vem antes da chave: a pagina da loja aberta e um clique da pessoa resolvem a maioria dos casos
        try { Start-Process 'ms-windows-store://pdp/?ProductId=9MZ1SNWT0N5D' } catch { '  a Microsoft Store nao abriu' }
        & (Join-Path $inst 'guardar-chave.ps1') -Mensagem -Passo 'Passo 2'
        "PROXIMO: quando ela disser que instalou: $ps\instalar.ps1`"$comConversa"
        $fim
        exit 1
    }
    if ('chave' -in $faltas) {
        # a chave falta ou o Google recusou: abre a pagina e a janela agora, e volta na hora (a pessoa cola com calma)
        & (Join-Path $inst 'guardar-chave.ps1') -AbrirPagina -Conversa $Conversa
        $resto = @($faltas | Where-Object { $_ -ne 'chave' })
        if ($resto.Count) { "FALTA: $($resto -join ', ') (e a chave: a janela ja esta aberta; mande a MENSAGEM PARA A PESSOA acima)"; exit 1 }
        'CHAVE: a pagina do Google e a janela "Guardar a chave do Gemini" abriram. Mande AGORA a MENSAGEM PARA A PESSOA acima, antes de esperar: ela precisa saber o que fazer.'
        exit 0
    }
    if ($faltas.Count) { $fim; exit 1 }
    "PROXIMO: $proxVideo"
    'PRONTO'
    exit 0
}

# ---- daqui para baixo, so no -Completo: a pessoa na janela, sem agente
Diz "Pronto: $versao" Green
$feitos | ForEach-Object { Diz $_ }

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
    $ja = @(Get-ChildItem -LiteralPath $boas -Filter *.mp4 -File -ErrorAction SilentlyContinue)
    if ($ja.Count) { Diz "Ja existe, de uma instalacao anterior: $($ja[0].FullName)" Green }
    else {
        Diz 'Um video curto, com voz, que mostra o que voce ganhou e como pedir.'
        Diz 'E de graca e leva uns 2 minutos para ficar pronto.'
        if (Sim 'Gerar e abrir o video agora?') {
            Diz 'Gerando a voz, os slides e o video. Deixe esta janela aberta...'
            $res = @(Fazer-BoasVindas $pwshExe $inst)
            $mp4 = $res | ForEach-Object { if ($_ -match '^Video: (.+?\.mp4)') { $Matches[1] } } | Select-Object -First 1
            $pdf = $res | ForEach-Object { if ($_ -match '^PDF: (.+?\.pdf)') { $Matches[1] } } | Select-Object -First 1
            if ($mp4 -and (Test-Path -LiteralPath $mp4)) {
                Diz "Pronto! Abrindo o video. Os arquivos (video, PDF e audio) ficaram em $boas" Green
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
    Diz 'Abra o app do Claude neste computador, clique em Code e escreva do seu jeito, como falaria com uma pessoa:'
    Diz '  "Me explica num video como funciona o financiamento de um carro."'
    Diz '  "Faz uma apresentacao sobre alimentacao saudavel."'
    Diz '  "Me responde por audio: como tirar mancha de vinho?"'
    Diz 'Nao gostou de algo? Diga o que mudar: "mais curto", "mais simples". Tudo fica em Documentos\Respostas estruturadas.'
    if (@($feitos | Where-Object { $_ -like 'Codex*' }).Count) { Diz 'No Codex, chame $respostas-estruturadas.' }
    exit 0
}
Passo 'Ainda nao esta pronto'
Diz 'Falta o que aparece como [falta] acima. Resolvido isso, de dois cliques no INSTALAR.cmd de novo:' Yellow
Diz 'ele instala por cima e pula o que ja esta pronto. Ou peca ajuda ao Claude, na aba Code: "siga o PRIMEIRO-USO da respostas-estruturadas".' Yellow
exit 1
