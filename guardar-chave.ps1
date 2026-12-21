# Guarda a chave do Gemini na variavel GEMINI_API_KEY do usuario, sem que ela passe pelo chat nem por arquivo.
# Quem conduz (Claude ou Codex) roda isto; o script abre uma janela do PowerShell onde a PESSOA cola a chave, que nao
# aparece na tela. A janela confere a chave com o Google (sem gastar cota de voz), guarda e fecha. Aqui volta so o resultado.
# Uso:
#   powershell -NoProfile -ExecutionPolicy Bypass -File guardar-chave.ps1 -AbrirPagina   abre a pagina da chave e a janela; volta na hora
#   pwsh -NoProfile -ExecutionPolicy Bypass -File guardar-chave.ps1 -Status [-Esperar <s>]   le o resultado (espera ate <s> segundos, no maximo 540)
#   -AbrirPagina -Outra   guarda MAIS UMA chave, na proxima vaga (GEMINI_API_KEY_2 a _9), sem mexer nas que ja existem. A voz troca de
#             chave sozinha quando uma chega ao limite do dia. O limite e do projeto do Google, e nao da chave.
#   -Janela  (interno) e a propria janela que pede a chave.
#   -Aqui [-AbrirPagina]  pede a chave nesta mesma janela (o instalar.ps1 -Completo, do INSTALAR.cmd); sai 0 se guardou ou manteve.
#   -Mensagem [-Passo <titulo>]  so imprime a MENSAGEM PARA A PESSOA (a mesma que o -AbrirPagina imprime), sem abrir nada. Com -Passo,
#             a de outra secao do PRIMEIRO-USO.md (o instalar.ps1 usa para as mensagens dele).
#   -Conversa <pasta>  a pasta da conversa do agente: entra no comando seguinte, que o -Status imprime quando a chave chega.
# O comando nao fica esperando a pessoa: os comandos do agente caem em 2 a 10 minutos. Por isso abrir e ler sao dois passos.
param([switch] $AbrirPagina, [switch] $Status, [int] $Esperar = 0, [switch] $Janela, [switch] $Aqui, [switch] $Mensagem, [string] $Passo = 'Passo 3', [string] $Conversa, [switch] $Outra)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$pagina = 'https://aistudio.google.com/apikey'
$tmp = [IO.Path]::GetTempPath()
$arqStatus = Join-Path $tmp 'respostas-estruturadas-chave.json'
$arqPid = Join-Path $tmp 'respostas-estruturadas-chave.pid'

# Onde a chave vai: a principal ou, com -Outra, a primeira vaga (sem nenhuma chave ainda, a vaga e a principal).
$nomes = @('GEMINI_API_KEY') + @(2..9 | ForEach-Object { "GEMINI_API_KEY_$_" })
$vaga = 'GEMINI_API_KEY'
if ($Outra) {
    $vaga = $nomes | Where-Object { -not [Environment]::GetEnvironmentVariable($_, 'User') } | Select-Object -First 1
    if (-not $vaga -and -not $Status) { 'FALHOU: as nove vagas de chave ja estao ocupadas. As outras vao, uma por linha, no arquivo %LOCALAPPDATA%\respostas-estruturadas\chaves-gemini.txt, que a propria pessoa edita.'; exit 1 }
}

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

# O que a pessoa precisa ler em cada parada: o primeiro bloco da secao "## <Passo>" do PRIMEIRO-USO.md (UTF-8), ao lado. O do
# passo 3 e o da chave, quando a pagina e a janela abrem.
# Sai do proprio script para que nenhum agente abra a janela sem explicar, mesmo sem ter lido o guia (visto em 09/12/2026:
# um pedido no meio de outra conversa abriu o navegador e a janela, e a pessoa nao soube o que fazer).
function Mensagem-Pronta([string] $secao = 'Passo 3') {
    $texto = ''
    $guia = Join-Path $PSScriptRoot 'PRIMEIRO-USO.md'
    if (Test-Path -LiteralPath $guia) {
        $t = [IO.File]::ReadAllText($guia, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
        $i = $t.IndexOf("## $secao")
        if ($i -ge 0) {
            $m = [regex]::Match($t.Substring($i), '(?s)```markdown\n(.*?)\n```')
            if ($m.Success) { $texto = $m.Groups[1].Value }
        }
    }
    if (-not $texto -and $secao -ne 'Passo 3') { return }
    if (-not $texto) {
        $texto = "**Falta so a chave da voz.** Abri a pagina do Google AI Studio e uma janela chamada **Guardar a chave do Gemini** (se ela nao aparecer, esta na barra de tarefas).`n`n" +
            "1. Entre com uma conta Google (um Gmail serve).`n2. Clique em **Create API key**.`n3. Copie a chave, pelo botao de copiar.`n" +
            "4. Cole na janela com **Ctrl+V** e aperte **Enter**.`n`nNao precisa me avisar: assim que voce colar, eu sigo sozinho."
    }
    if ($secao -ne 'Passo 3') { 'MENSAGEM PARA A PESSOA (mande como texto normal; troque so o que estiver entre < >):' }
    else { 'MENSAGEM PARA A PESSOA (mande agora, como texto normal, antes de esperar a chave: sem ela, a pessoa ve o navegador e a janela abrirem e nao sabe o que fazer):' }
    $texto -split "`n"
    'FIM DA MENSAGEM'
}
if ($Mensagem) { Mensagem-Pronta $Passo; exit 0 }

function Pedir-Chave {
    Write-Host ''
    Write-Host '  Guardar a chave do Gemini (a voz da skill respostas-estruturadas)' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  A chave e gratis e fica so neste computador. Na pagina do Google AI Studio que abriu no navegador'
    Write-Host "  ($pagina):"
    Write-Host '  1. Entre com uma conta Google (um Gmail serve). Na primeira vez, o Google pede para aceitar os termos.'
    if ($Outra) { Write-Host '  2. Escolha uma chave de outro projeto seu do Google: duas do mesmo projeto dividem o mesmo limite.' }
    else { Write-Host '  2. Se ja houver uma chave na lista, use essa. Se nao, clique em "Create API key" (Criar chave de API) e aceite o que ele sugerir.' }
    Write-Host '  3. Copie a chave (uma linha comprida que comeca com AQ. ou AIza), pelo botao de copiar ao lado dela.'
    Write-Host '  4. Volte aqui, cole com Ctrl+V (ou o botao direito do mouse) e aperte Enter.'
    Write-Host ''
    Write-Host '  Ao colar, aparecem so asteriscos (****): e de proposito, para ninguem ver a chave.' -ForegroundColor DarkGray
    $antes = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
    if ($Outra -and $antes) { Write-Host '  Esta e MAIS UMA chave: as que ja estao guardadas continuam. Enter vazio desiste.' -ForegroundColor Yellow }
    elseif ($antes) { Write-Host '  Ja existe uma chave guardada. Colar uma nova substitui; Enter vazio mantem a atual.' -ForegroundColor Yellow }
    Write-Host ''
    $resultado = [ordered]@{ resultado = 'nao-guardada'; detalhe = 'tres tentativas sem uma chave valida'; modelos_tts = 0 }
    for ($tentativa = 1; $tentativa -le 3; $tentativa++) {
        try { $seguro = Read-Host '  Cole a chave e aperte Enter' -AsSecureString }
        catch { $resultado.detalhe = "a janela nao conseguiu ler o teclado: $($_.Exception.Message)"; break }
        $k = if ($seguro) { ([Net.NetworkCredential]::new('', $seguro).Password).Trim().Trim('"', "'") } else { '' }
        if (-not $k) {
            if ($antes) { $resultado = [ordered]@{ resultado = 'mantida'; detalhe = 'Enter vazio: nada mudou'; modelos_tts = 0 }; break }
            Write-Host '  Nada foi colado. Tente de novo.' -ForegroundColor Yellow; continue
        }
        if ($k -match '\s' -or $k.Length -lt 30) { Write-Host '  Isso nao parece uma chave (tem espaco ou e curta demais). Copie de novo pelo botao de copiar.' -ForegroundColor Yellow; continue }
        if ($Outra -and @($nomes | Where-Object { [Environment]::GetEnvironmentVariable($_, 'User') -ceq $k }).Count) {
            Write-Host '  Essa chave ja esta guardada. Copie outra, de outro projeto do Google.' -ForegroundColor Yellow
            $resultado.detalhe = 'a chave colada ja estava guardada'; continue
        }
        Write-Host '  Conferindo com o Google...'
        $t = Testar-Chave $k
        if ($t.estado -eq 'recusada') { Write-Host "  Nao deu: $($t.erro). Copie de novo e cole." -ForegroundColor Yellow; $resultado.detalhe = $t.erro; continue }
        [Environment]::SetEnvironmentVariable($vaga, $k, 'User')
        if ($t.estado -eq 'valida') {
            $resultado = [ordered]@{ resultado = 'guardada'; detalhe = "a chave vale e ficou na variavel $vaga do usuario"; modelos_tts = $t.tts }
            Write-Host ''
            Write-Host "  Pronto! A chave funciona e ficou guardada neste computador." -ForegroundColor Green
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

# O comando seguinte sai sempre daqui, com a pasta da conversa, para o agente nao precisar montar nada.
$comConversa = if ($Conversa) { ' -Conversa "' + $Conversa + '"' } else { '' }
function Proximo-Esperar {
    "PROXIMO: depois de mandar a mensagem acima, ja e em segundo plano: powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Status -Esperar 540$(if ($Outra) { ' -Outra' })$comConversa (volta assim que a pessoa colar; ela nao precisa avisar)"
}
function Proximo-Video {
    if ($Outra) {
        $n = @($nomes | Where-Object { [Environment]::GetEnvironmentVariable($_, 'User') }).Count
        "PROXIMO: diga numa linha que agora sao $n chaves guardadas e que a troca e automatica, e volte ao que ela quer fazer (passo 6 do PRIMEIRO-USO.md)."
        return
    }
    $inst = Join-Path $PSScriptRoot 'instalar.ps1'
    "PROXIMO: ja, sem perguntar: se a pessoa pediu a skill para uma tarefa, faca a tarefa pelo SKILL.md desta pasta, nesta conversa; se nao, diga numa linha que a chave chegou e que o video de boas-vindas leva uns 2 minutos, e rode em segundo plano: powershell -NoProfile -ExecutionPolicy Bypass -File `"$inst`" -BoasVindas$comConversa"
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
            'guardada' { "OK: chave guardada e conferida com o Google ($($r.modelos_tts) modelos de voz visiveis). Ela ja vale para os proximos comandos."; Proximo-Video; exit 0 }
            'guardada-sem-conferir' { "GUARDADA SEM CONFERIR: $($r.detalhe). Rode o conferir.ps1 -TestarChave quando a internet deixar."; exit 0 }
            'mantida' { 'OK: a pessoa apertou Enter sem colar; as chaves continuam como estavam.'; Proximo-Video; exit 0 }
            default { "NAO GUARDADA: $($r.detalhe)"; exit 1 }
        }
    }
    if (Janela-Aberta) { 'AINDA ABERTA: a janela "Guardar a chave do Gemini" espera a pessoa colar a chave. Rode -Status de novo depois.'; exit 2 }
    Remove-Item -LiteralPath $arqPid -Force -ErrorAction SilentlyContinue
    'NAO GUARDADA: a janela foi fechada sem guardar (ou nao chegou a abrir). Rode o -AbrirPagina de novo.'; exit 1
}

# ---- abrir: a pagina (se pedido) e a janela; volta na hora
$passoChave = if ($Outra) { 'Passo 5' } else { 'Passo 3' }
if ($env:OS -ne 'Windows_NT') { 'FALHOU: a skill so roda no Windows.'; exit 1 }
if (Janela-Aberta) { 'JA ABERTA: a janela "Guardar a chave do Gemini" ja esta aberta (veja a barra de tarefas). Use -Status para ler o resultado.'; Mensagem-Pronta $passoChave; Proximo-Esperar; exit 2 }
Remove-Item -LiteralPath $arqStatus, $arqPid -Force -ErrorAction SilentlyContinue
if ($AbrirPagina) { Start-Process $pagina; "Abri a pagina do Google AI Studio no navegador: $pagina" }
$pwsh = (Get-Process -Id $PID).Path
$exe = [IO.Path]::GetFileNameWithoutExtension($pwsh)   # pwsh ou powershell: o que estiver rodando este script
try {
    $p = Start-Process -FilePath $pwsh -ArgumentList @(@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Janela') + @(if ($Outra) { '-Outra' })) -PassThru
    Set-Content -LiteralPath $arqPid -Value $p.Id -Encoding ascii
}
catch {
    'FALHOU: nao consegui abrir a janela do PowerShell.'
    'Peca a pessoa para abrir o PowerShell (menu Iniciar, "PowerShell") e rodar:'
    "  $exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Janela$(if ($Outra) { ' -Outra' })"
    exit 1
}
'ABERTA: uma janela do PowerShell chamada "Guardar a chave do Gemini" espera a pessoa colar a chave (se nao aparecer na frente, esta na barra de tarefas).'
Mensagem-Pronta $passoChave
Proximo-Esperar
