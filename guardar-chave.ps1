# Guarda a chave do Gemini na variavel GEMINI_API_KEY do usuario, sem que ela passe pelo chat nem por arquivo.
# Quem conduz (Claude ou Codex) roda isto; o script abre uma janela do PowerShell onde a PESSOA cola a chave, que nao
# aparece na tela. A janela confere a chave com o Google (sem gastar cota de voz), guarda e fecha. Aqui volta so o resultado.
# Uso:
#   powershell -NoProfile -ExecutionPolicy Bypass -File guardar-chave.ps1 -AbrirPagina   abre a pagina da chave e a janela; volta na hora
#   pwsh -NoProfile -ExecutionPolicy Bypass -File guardar-chave.ps1 -Status [-Esperar <s>]   le o resultado (espera ate <s> segundos, no maximo 540)
#   -Janela  (interno) e a propria janela que pede a chave.
#   -Aqui [-AbrirPagina]  pede a chave nesta mesma janela (o instalar.ps1 -Completo, do INSTALAR.cmd); sai 0 se guardou ou manteve.
# O comando nao fica esperando a pessoa: os comandos do agente caem em 2 a 10 minutos. Por isso abrir e ler sao dois passos.
param([switch] $AbrirPagina, [switch] $Status, [int] $Esperar = 0, [switch] $Janela, [switch] $Aqui)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$pagina = 'https://aistudio.google.com/apikey'
$tmp = [IO.Path]::GetTempPath()
$arqStatus = Join-Path $tmp 'respostas-estruturadas-chave.json'
$arqPid = Join-Path $tmp 'respostas-estruturadas-chave.pid'

function Testar-Chave([string] $k) {
    try {
        $r = Invoke-RestMethod -Uri 'https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000' -Headers @{ 'x-goog-api-key' = $k } -TimeoutSec 30
        return [pscustomobject]@{ estado = 'valida'; tts = @($r.models | Where-Object { $_.name -match 'tts' }).Count; erro = '' }
    }
    catch {
        $cod = try { [int]$_.Exception.Response.StatusCode } catch { 0 }
        if ($cod -in 400, 401, 403) { return [pscustomobject]@{ estado = 'recusada'; tts = 0; erro = "o Google recusou a chave (HTTP $cod)" } }
        return [pscustomobject]@{ estado = 'sem-rede'; tts = 0; erro = "sem resposta do Google: $($_.Exception.Message)" }
    }
}

function Pedir-Chave {
    Write-Host ''
    Write-Host '  Guardar a chave do Gemini (a voz da skill respostas-estruturadas)' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  A chave e gratis e fica so neste computador. Na pagina do Google AI Studio que abriu no navegador'
    Write-Host "  ($pagina):"
    Write-Host '  1. Entre com uma conta Google (um Gmail serve). Na primeira vez, o Google pede para aceitar os termos.'
    Write-Host '  2. Clique em "Create API key" (Criar chave de API). Se pedir um projeto, aceite o que o Google sugerir.'
    Write-Host '  3. Copie a chave (a linha comprida que comeca com AIza), pelo botao de copiar ao lado dela.'
    Write-Host '  4. Volte aqui, cole com Ctrl+V (ou o botao direito do mouse) e aperte Enter.'
    Write-Host ''
    Write-Host '  A chave nao aparece enquanto voce cola: e de proposito.' -ForegroundColor DarkGray
    $antes = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
    if ($antes) { Write-Host '  Ja existe uma chave guardada. Colar uma nova substitui; Enter vazio mantem a atual.' -ForegroundColor Yellow }
    Write-Host ''
    $resultado = [ordered]@{ resultado = 'nao-guardada'; detalhe = 'tres tentativas sem uma chave valida'; modelos_tts = 0 }
    for ($tentativa = 1; $tentativa -le 3; $tentativa++) {
        try { $seguro = Read-Host '  Cole a chave e aperte Enter' -AsSecureString }
        catch { $resultado.detalhe = "a janela nao conseguiu ler o teclado: $($_.Exception.Message)"; break }
        $k = if ($seguro) { ([Net.NetworkCredential]::new('', $seguro).Password).Trim().Trim('"', "'") } else { '' }
        if (-not $k) {
            if ($antes) { $resultado = [ordered]@{ resultado = 'mantida'; detalhe = 'Enter vazio: a chave anterior continua'; modelos_tts = 0 }; break }
            Write-Host '  Nada foi colado. Tente de novo.' -ForegroundColor Yellow; continue
        }
        if ($k -match '\s' -or $k.Length -lt 30) { Write-Host '  Isso nao parece uma chave (tem espaco ou e curta demais). Copie de novo pelo botao de copiar.' -ForegroundColor Yellow; continue }
        Write-Host '  Conferindo com o Google...'
        $t = Testar-Chave $k
        if ($t.estado -eq 'recusada') { Write-Host "  Nao deu: $($t.erro). Copie de novo e cole." -ForegroundColor Yellow; $resultado.detalhe = $t.erro; continue }
        [Environment]::SetEnvironmentVariable('GEMINI_API_KEY', $k, 'User')
        if ($t.estado -eq 'valida') {
            $resultado = [ordered]@{ resultado = 'guardada'; detalhe = 'a chave vale e ficou na variavel GEMINI_API_KEY do usuario'; modelos_tts = $t.tts }
            Write-Host ''
            Write-Host "  Pronto! A chave vale ($($t.tts) modelos de voz visiveis) e ficou guardada neste computador." -ForegroundColor Green
        }
        else {
            # rede da empresa ou proxy: a chave pode estar certa; guarda e avisa que nao foi conferida
            $resultado = [ordered]@{ resultado = 'guardada-sem-conferir'; detalhe = $t.erro; modelos_tts = 0 }
            Write-Host ''
            Write-Host '  A chave ficou guardada, mas nao deu para conferir com o Google (internet ou rede da empresa).' -ForegroundColor Yellow
        }
        break
    }
    $k = $null
    if ($resultado.resultado -eq 'nao-guardada') { Write-Host "  A chave nao foi guardada: $($resultado.detalhe)." -ForegroundColor Yellow }
    return $resultado
}

# ---- pedir a chave: numa janela aberta pelo agente (-Janela) ou na janela em que a pessoa ja esta (-Aqui, do INSTALAR.cmd)
if ($Janela -or $Aqui) {
    # sem teclado (num agente), o Read-Host -AsSecureString esperaria para sempre um console que ninguem ve
    if ($Aqui -and [Console]::IsInputRedirected) { 'FALHOU: -Aqui pede a chave pelo teclado desta janela. Num agente, use -AbrirPagina e depois -Status.'; exit 4 }
    if ($Janela) { $Host.UI.RawUI.WindowTitle = 'Guardar a chave do Gemini' }
    if ($Aqui -and $AbrirPagina) { try { Start-Process $pagina } catch { Write-Host "  Abra no navegador: $pagina" -ForegroundColor Yellow } }
    $resultado = Pedir-Chave
    if ($Aqui) { if ($resultado.resultado -eq 'nao-guardada') { exit 1 }; exit 0 }
    $resultado | ConvertTo-Json | Set-Content -LiteralPath $arqStatus -Encoding utf8
    Write-Host '  Pode voltar para o Claude. Esta janela fecha sozinha em 5 segundos.'
    Start-Sleep -Seconds 5
    exit 0
}

function Janela-Aberta {
    if (-not (Test-Path -LiteralPath $arqPid)) { return $false }
    $id = 0; [void][int]::TryParse((Get-Content -LiteralPath $arqPid -Raw).Trim(), [ref]$id)
    $p = if ($id) { Get-Process -Id $id -ErrorAction SilentlyContinue }
    return [bool]($p -and $p.ProcessName -match 'pwsh|powershell')
}

if ($Status) {
    $ate = (Get-Date).AddSeconds([math]::Min([math]::Max($Esperar, 0), 540))
    while (-not (Test-Path -LiteralPath $arqStatus) -and (Janela-Aberta) -and (Get-Date) -lt $ate) { Start-Sleep -Seconds 2 }
    if (Test-Path -LiteralPath $arqStatus) {
        $r = Get-Content -LiteralPath $arqStatus -Raw -Encoding utf8 | ConvertFrom-Json
        Remove-Item -LiteralPath $arqStatus, $arqPid -Force -ErrorAction SilentlyContinue
        switch ($r.resultado) {
            'guardada' { "OK: chave guardada e conferida com o Google ($($r.modelos_tts) modelos de voz visiveis). Ela ja vale para os proximos comandos."; exit 0 }
            'guardada-sem-conferir' { "GUARDADA SEM CONFERIR: $($r.detalhe). Rode o conferir.ps1 -TestarChave quando a internet deixar."; exit 0 }
            'mantida' { 'OK: a pessoa manteve a chave que ja existia.'; exit 0 }
            default { "NAO GUARDADA: $($r.detalhe)"; exit 1 }
        }
    }
    if (Janela-Aberta) { 'AINDA ABERTA: a janela "Guardar a chave do Gemini" espera a pessoa colar a chave. Rode -Status de novo depois.'; exit 2 }
    Remove-Item -LiteralPath $arqPid -Force -ErrorAction SilentlyContinue
    'NAO GUARDADA: a janela foi fechada sem guardar (ou nao chegou a abrir). Rode o -AbrirPagina de novo.'; exit 1
}

# ---- abrir: a pagina (se pedido) e a janela; volta na hora
if ($env:OS -ne 'Windows_NT') { 'FALHOU: a skill so roda no Windows.'; exit 1 }
if (Janela-Aberta) { 'JA ABERTA: a janela "Guardar a chave do Gemini" ja esta aberta (veja a barra de tarefas). Use -Status para ler o resultado.'; exit 2 }
Remove-Item -LiteralPath $arqStatus, $arqPid -Force -ErrorAction SilentlyContinue
if ($AbrirPagina) { Start-Process $pagina; "Abri a pagina do Google AI Studio no navegador: $pagina" }
$pwsh = (Get-Process -Id $PID).Path
$exe = [IO.Path]::GetFileNameWithoutExtension($pwsh)   # pwsh ou powershell: o que estiver rodando este script
try {
    $p = Start-Process -FilePath $pwsh -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Janela') -PassThru
    Set-Content -LiteralPath $arqPid -Value $p.Id -Encoding ascii
}
catch {
    'FALHOU: nao consegui abrir a janela do PowerShell.'
    'Peca a pessoa para abrir o PowerShell (menu Iniciar, "PowerShell") e rodar:'
    "  $exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Janela"
    exit 1
}
'ABERTA: uma janela do PowerShell chamada "Guardar a chave do Gemini" espera a pessoa colar a chave (se nao aparecer na frente, esta na barra de tarefas).'
"Ja, em segundo plano, rode: $exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Status -Esperar 540 (volta assim que a pessoa colar; ela nao precisa avisar)"
