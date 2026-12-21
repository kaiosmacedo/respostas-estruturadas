<#
  Funções comuns dos scripts de áudio pela API do Gemini (gerar_audio_gemini.ps1 e conferir_audio_gemini.ps1).

  Uso no plano gratuito:
  - Cada pedido fica registrado em uso-gemini.jsonl, ao lado deste módulo, com o dia da cota (meia-noite do
    Pacífico, 5h em Brasília no horário padrão), o rótulo da chave e o resultado. Não grava a chave nem o texto.
  - Rodízio de chaves: a cota é por chave e por modelo (Get-ChavesGemini). O gerador de voz escolhe a chave pelo rótulo
    (Use-ChaveGemini) e tenta o mesmo modelo em todas antes do modelo seguinte; a conferência anda uma chave por vez
    (Use-ProximaChaveGemini). Esgotadas todas, vale a cláusula pétrea: parar e perguntar a quem pediu.
  - Entre dois pedidos ao mesmo modelo, espera o intervalo mínimo, contado pelo registro, mesmo entre execuções.
  - HTTP 429 por minuto: espera o tempo que a API pede e tenta de novo.
  - HTTP 429 por dia: lança CotaDiariaEsgotada, com o teto e a hora em que volta; quem chamou decide se troca de modelo.
#>

$script:Endpoint = 'https://generativelanguage.googleapis.com/v1beta/interactions'
$script:Registro = Join-Path $PSScriptRoot 'uso-gemini.jsonl'
$script:FusoPacifico = [TimeZoneInfo]::FindSystemTimeZoneById('Pacific Standard Time')

class CotaDiariaEsgotada : Exception {
    [string] $Modelo; [int] $Teto; [string] $Volta
    CotaDiariaEsgotada([string] $m, [int] $t, [string] $v, [string] $msg) : base($msg) { $this.Modelo = $m; $this.Teto = $t; $this.Volta = $v }
}

# Modelos de fala do Gemini que a skill tenta, nesta ordem, quando a cota do dia de um acaba. Cada um tem cota propria.
# Conferido em 03/12/2026 pela lista de modelos da API (GET v1beta/models) e por um pedido curto a cada um:
#   - os 3.8 aceitam o estilo como anotacao (speech_metadata); os mais antigos recusam (HTTP 400) e recebem o estilo no texto;
#   - o gemini-2.5-pro-preview-tts fica fora: teto 0 no plano gratuito.
# Ao sair modelo novo, liste de novo e acrescente aqui.
$script:ModelosTts = @('gemini-3.8-flash-lite-tts', 'gemini-3.8-flash-tts', 'gemini-3.1-flash-tts-preview', 'gemini-2.5-flash-preview-tts')
function Get-ModelosTtsReserva { $script:ModelosTts }
function Test-EstiloPorAnotacao([string] $Modelo) { $Modelo -like 'gemini-3.8-*' }

function Assert-ModeloGeminiTts([string] $Modelo) {
    if ($Modelo -cnotmatch '^gemini-[a-z0-9][a-z0-9.-]*-tts(-preview)?$') {
        throw "O áudio exige um modelo TTS do Gemini. Modelo recusado: $Modelo"
    }
}

function Assert-AudioGemini {
    param([Parameter(Mandatory)] $Manifesto, [Parameter(Mandatory)] [string] $Pasta)
    $interacoes = @($Manifesto.interacoes | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($Manifesto.provedor -cne 'gemini' -or $Manifesto.api -cne $script:Endpoint -or $interacoes.Count -eq 0) {
        throw 'Origem Gemini ausente ou incompatível no manifesto. Interrompa o áudio e consulte o usuário.'
    }
    $modelos = @($Manifesto.modelos)
    if ($modelos.Count -eq 0) { throw 'O manifesto não identifica o modelo Gemini TTS.' }
    foreach ($modelo in $modelos) { Assert-ModeloGeminiTts $modelo }
    if (-not $Manifesto.arquivo -or [IO.Path]::GetFileName([string]$Manifesto.arquivo) -cne $Manifesto.arquivo) {
        throw 'Arquivo de áudio inválido no manifesto Gemini.'
    }
    $arquivo = Join-Path $Pasta $Manifesto.arquivo
    $hash = (Get-FileHash -LiteralPath $arquivo -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -cne $Manifesto.sha256) { throw 'O áudio diverge do hash registrado no manifesto Gemini.' }
}

# ---------------------------------------------------------------- chaves (rodizio)
# A cota gratuita e por projeto do Google (o da chave), por modelo e por dia: duas chaves do mesmo projeto dividem a mesma.
# O registro conta por chave. As chaves extras entram em ordem:
#   GEMINI_API_KEY (a principal), GEMINI_API_KEY_2 ... GEMINI_API_KEY_9, e depois, se existir, uma por linha em
#   %LOCALAPPDATA%\respostas-estruturadas\chaves-gemini.txt (fora do kit e do git; linha vazia e linha com # ficam de fora).
# Quem chama decide a ordem: a voz tenta o mesmo modelo em todas as chaves antes de mudar de modelo (Use-ChaveGemini); a
# transcricao da conferencia tenta todos os modelos de uma chave antes da proxima (Use-ProximaChaveGemini).
# So o rotulo (o nome da variavel ou "arquivo:N") aparece em log, tela ou registro de uso. O valor, nunca.
$script:Chaves = $null
$script:iChave = 0

function Get-ChavesGemini {
    if ($null -ne $script:Chaves) { return $script:Chaves }
    $lista = [Collections.Generic.List[object]]::new()
    $vistas = [Collections.Generic.HashSet[string]]::new()
    foreach ($nome in @('GEMINI_API_KEY') + @(2..9 | ForEach-Object { "GEMINI_API_KEY_$_" })) {
        # A do usuario vem antes: trocada pelo guardar-chave, a do processo so se atualiza quando o app reabre.
        $v = [Environment]::GetEnvironmentVariable($nome, 'User')
        if (-not $v) { $v = [Environment]::GetEnvironmentVariable($nome) }
        if ($v -and $vistas.Add($v.Trim())) { $lista.Add([pscustomobject]@{ Rotulo = $nome; Valor = $v.Trim() }) }
    }
    $arquivo = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'respostas-estruturadas\chaves-gemini.txt'
    if (Test-Path -LiteralPath $arquivo) {
        $n = 0
        foreach ($linha in (Get-Content -LiteralPath $arquivo -Encoding utf8)) {
            $v = $linha.Trim()
            if (-not $v -or $v.StartsWith('#')) { continue }
            $n++
            if ($vistas.Add($v)) { $lista.Add([pscustomobject]@{ Rotulo = "arquivo:$n"; Valor = $v }) }
        }
    }
    $script:Chaves = @($lista)
    $script:Chaves
}

function Reset-ChavesGemini { $script:Chaves = $null; $script:iChave = 0 }

function Get-ChaveGemini {
    $ch = @(Get-ChavesGemini)
    if (-not $ch.Count) { throw "Falta a chave: defina a variável de ambiente GEMINI_API_KEY do usuário (a chave do Google AI Studio). Os scripts não procuram a chave em outro lugar." }
    $ch[[math]::Min($script:iChave, $ch.Count - 1)].Valor
}

function Get-RotuloChaveGemini {
    $ch = @(Get-ChavesGemini)
    if (-not $ch.Count) { return 'GEMINI_API_KEY' }
    $ch[[math]::Min($script:iChave, $ch.Count - 1)].Rotulo
}

# Passa para a proxima chave do rodizio. $false quando nao ha mais nenhuma: aí vale a cláusula pétrea (parar e perguntar).
function Use-ProximaChaveGemini {
    $ch = @(Get-ChavesGemini)
    if ($script:iChave + 1 -ge $ch.Count) { return $false }
    $script:iChave++
    return $true
}

# Passa a usar a chave deste rotulo.
function Use-ChaveGemini([string] $Rotulo) {
    $i = [array]::IndexOf(@(Get-ChavesGemini | ForEach-Object { $_.Rotulo }), $Rotulo)
    if ($i -lt 0) { throw "Chave fora do rodízio: $Rotulo" }
    $script:iChave = $i
}

function Get-DiaDaCota([datetime] $utc = [datetime]::UtcNow) {
    [TimeZoneInfo]::ConvertTimeFromUtc($utc, $script:FusoPacifico).ToString('yyyy-MM-dd')
}

function Add-RegistroUso([string] $modelo, [string] $tipo, [string] $resultado, [int] $caracteres, [string] $detalhe) {
    $agora = [datetime]::UtcNow
    # "chave": so o rotulo, nunca o valor. A cota e por chave, entao o uso do dia e contado por chave e modelo.
    $linha = [ordered]@{ utc = $agora.ToString('yyyy-MM-ddTHH:mm:ssZ'); dia_cota = Get-DiaDaCota $agora; chave = Get-RotuloChaveGemini; modelo = $modelo; tipo = $tipo; resultado = $resultado; caracteres = $caracteres; detalhe = $detalhe } |
        ConvertTo-Json -Compress
    Add-Content -LiteralPath $script:Registro -Value $linha -Encoding utf8
}

function Get-RegistroUso {
    if (-not (Test-Path $script:Registro)) { return @() }
    @(Get-Content -LiteralPath $script:Registro -Encoding utf8 | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
}

# Resumo do dia da cota: pedidos por chave e modelo, com os aceitos e os recusados, e o teto diário já visto em algum 429.
# Linha antiga, de antes do rodízio, conta como a chave principal.
function Get-UsoDoDia {
    $hoje = Get-DiaDaCota
    $reg = @(Get-RegistroUso | ForEach-Object {
            if (-not $_.chave) { $_ | Add-Member -NotePropertyName chave -NotePropertyValue 'GEMINI_API_KEY' -Force }
            $_
        })
    $tetos = @{}
    foreach ($r in $reg) { if ($r.resultado -eq '429-dia' -and $r.detalhe -match 'teto=(\d+)') { $tetos["$($r.chave)|$($r.modelo)"] = [int]$Matches[1] } }
    $reg | Where-Object { $_.dia_cota -eq $hoje } | Group-Object { "$($_.chave)|$($_.modelo)" } | ForEach-Object {
        [pscustomobject]@{
            Chave = $_.Group[0].chave
            Modelo = $_.Group[0].modelo
            Pedidos = $_.Count
            Aceitos = @($_.Group | Where-Object { $_.resultado -eq 'ok' }).Count
            Recusados = @($_.Group | Where-Object { $_.resultado -like '429*' }).Count
            TetoDiarioVisto = $tetos[$_.Name]
        }
    }
}

# Quanto sobra hoje em cada chave do rodízio, também nas que ainda não foram usadas: uma chave cheia não quer dizer que
# a cota acabou (em 20/12/2026 a tela somava os pedidos sem dizer a chave, e o áudio parou com duas chaves livres).
# O teto é o já visto em algum 429 daquele modelo, em qualquer chave; sem nenhum visto, Teto e Sobram ficam vazios.
# teto=0 no registro é a recusa que não disse o número: não conta como teto, senão o modelo pareceria sem cota todo dia.
function Get-SaldoDoDia([string[]] $Modelos) {
    $uso = @(Get-UsoDoDia)
    $tetos = @{}
    foreach ($r in @(Get-RegistroUso)) { if ($r.resultado -eq '429-dia' -and $r.detalhe -match 'teto=([1-9]\d*)') { $tetos[[string]$r.modelo] = [int]$Matches[1] } }
    $recusas = @(Get-RegistroUso | Where-Object { $_.dia_cota -eq (Get-DiaDaCota) -and $_.resultado -eq '429-dia' })
    foreach ($m in $Modelos) {
        foreach ($c in @(Get-ChavesGemini)) {
            $u = $uso | Where-Object { $_.Modelo -eq $m -and $_.Chave -eq $c.Rotulo } | Select-Object -First 1
            $aceitos = if ($u) { [int]$u.Aceitos } else { 0 }
            $recusou = @($recusas | Where-Object { $_.modelo -eq $m -and $(if ($_.chave) { $_.chave } else { 'GEMINI_API_KEY' }) -eq $c.Rotulo }).Count -gt 0
            $teto = $tetos[$m]
            [pscustomobject]@{ Modelo = $m; Chave = $c.Rotulo; Aceitos = $aceitos; Teto = $teto; Sobram = $(if ($recusou) { 0 } elseif ($null -ne $teto) { [math]::Max(0, $teto - $aceitos) } else { $null }) }
        }
    }
}

function Wait-IntervaloMinimo([string] $modelo, [int] $segundos) {
    if ($segundos -le 0) { return }
    # O limite por minuto é da chave: o pedido anterior de outra chave não conta.
    $rotulo = Get-RotuloChaveGemini
    $ultimo = Get-RegistroUso | Where-Object { $_.modelo -eq $modelo -and ($(if ($_.chave) { $_.chave } else { 'GEMINI_API_KEY' }) -eq $rotulo) } | Select-Object -Last 1
    if (-not $ultimo) { return }
    # ConvertFrom-Json já devolve a data; em texto, ler em formato invariante (a cultura pt-BR quebraria).
    $quando = if ($ultimo.utc -is [datetime]) { $ultimo.utc.ToUniversalTime() } else {
        [datetime]::Parse([string]$ultimo.utc, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal') }
    $passou = ([datetime]::UtcNow - $quando).TotalSeconds
    if ($passou -lt $segundos) {
        $falta = [math]::Ceiling($segundos - $passou)
        Write-Host ("  intervalo mínimo: esperando {0} s antes do próximo pedido a {1}." -f $falta, $modelo)
        Start-Sleep -Seconds $falta
    }
}

# Lê a mensagem do 429 ("limit: 20 requests per day on Free Tier. Please retry in 18h41m31s").
function Get-Info429([string] $mensagem) {
    $periodo = $null; $teto = 0; $espera = 0
    if ($mensagem -match 'limit:\s*(\d+)\s*(?:requests|tokens)?\s*per\s*(minute|day|hour)') { $teto = [int]$Matches[1]; $periodo = $Matches[2] }
    elseif ($mensagem -match '(?i)per\s*day|PerDay|daily') { $periodo = 'day' }
    elseif ($mensagem -match '(?i)per\s*minute|PerMinute') { $periodo = 'minute' }
    if ($mensagem -match 'retry in\s*((\d+)h)?\s*((\d+)m(?!s))?\s*(([\d.]+)s)?') {
        $espera = [double]('0' + $Matches[2]) * 3600 + [double]('0' + $Matches[4]) * 60 + [double]('0' + $Matches[6])
    }
    [pscustomobject]@{ Periodo = $periodo; Teto = $teto; EsperaSeg = [math]::Ceiling($espera) }
}

# Por que um pedido falhou, para quem chamou decidir o próximo passo:
# 'cota' (a do dia acabou, ou o limite por minuto não passou depois das tentativas): na voz, o mesmo modelo na próxima chave e,
#   sem cota dele em nenhuma, o próximo modelo;
# 'chave' (inválida, vencida ou bloqueada: o Google responde 400 com "API key", 401 ou 403): próxima chave direto, porque
#   nenhum modelo a resolve e uma chave ruim não pode parar as boas;
# 'modelo' (o modelo recusou o pedido ou falhou depois das novas tentativas: o 400 do 3.1-flash-tts-preview em 10/12, que
#   o 2.5 atendeu): próximo modelo;
# $null (o resto, como a rede fora do ar): parar.
function Get-TipoFalhaVoz([Exception] $e) {
    if ($e.GetType().Name -eq 'CotaDiariaEsgotada' -or $e.Message -match '^Limite por minuto do ') { return 'cota' }
    if ($e.Message -match '^Falha na API do Gemini \([^,]+, HTTP (401|403)\)' -or $e.Message -match '^Falha na API do Gemini \([^,]+, HTTP 400\): .*API key') { return 'chave' }
    if ($e.Message -match '^Falha na API do Gemini \([^,]+, HTTP (400|404|500|502|503|504)\)' -or $e.Message -eq 'A resposta não trouxe áudio.') { return 'modelo' }
    return $null
}

# POST na API Interactions. Devolve o objeto da resposta. Trata 429 e erros passageiros.
function Invoke-Gemini {
    param(
        [Parameter(Mandatory)] [hashtable] $Corpo,
        [Parameter(Mandatory)] [string] $Tipo,
        [int] $Caracteres = 0,
        [int] $IntervaloMinSeg = 20,
        [int] $TimeoutSeg = 480,
        [int] $MaxTentativas = 6,
        [hashtable] $CabecalhosExtras = @{}
    )
    $modelo = $Corpo.model
    $bytes = [Text.Encoding]::UTF8.GetBytes(($Corpo | ConvertTo-Json -Depth 12))
    for ($t = 1; ; $t++) {
        Wait-IntervaloMinimo $modelo $IntervaloMinSeg
        $chave = Get-ChaveGemini
        $cab = @{ 'x-goog-api-key' = $chave } + $CabecalhosExtras
        try {
            $r = Invoke-RestMethod -Method Post -Uri $script:Endpoint -Headers $cab -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec $TimeoutSeg
            Add-RegistroUso $modelo $Tipo 'ok' $Caracteres ''
            return $r
        } catch {
            $status = $null; if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
            $msg = $_.ErrorDetails.Message
            if ($msg) { try { $msg = ($msg | ConvertFrom-Json).error.message } catch {} } else { $msg = $_.Exception.Message }
            if ($status -eq 429) {
                $info = Get-Info429 $msg
                if ($info.Periodo -eq 'day' -or $info.EsperaSeg -gt 600) {
                    $volta = [datetime]::Now.AddSeconds($info.EsperaSeg).ToString('dd/MM HH:mm')
                    Add-RegistroUso $modelo $Tipo '429-dia' $Caracteres ("teto={0}" -f $info.Teto)
                    throw [CotaDiariaEsgotada]::new($modelo, $info.Teto, $volta, ("Cota diária do {0} esgotada (teto {1} pedidos por dia no plano gratuito); volta por volta de {2}." -f $modelo, $info.Teto, $volta))
                }
                Add-RegistroUso $modelo $Tipo '429-minuto' $Caracteres ("teto={0};espera={1}" -f $info.Teto, $info.EsperaSeg)
                if ($t -ge $MaxTentativas) { throw "Limite por minuto do ${modelo}: $MaxTentativas tentativas sem sucesso. $msg" }
                $espera = [math]::Max($info.EsperaSeg, 15) + 2
                Write-Host ("  {0}: limite por minuto{1}; esperando {2} s." -f $modelo, $(if ($info.Teto) { " ($($info.Teto)/min)" } else { '' }), $espera)
                Start-Sleep -Seconds $espera
                continue
            }
            $passageiro = ($status -in 500, 502, 503, 504) -or ((-not $status) -and ($msg -match 'Timeout|timed out|canceled'))
            Add-RegistroUso $modelo $Tipo $(if ($status) { "erro-$status" } else { 'erro-tempo' }) $Caracteres ''
            if ($passageiro -and $t -lt [math]::Min($MaxTentativas, 4)) {
                $espera = @(10, 30, 60)[[math]::Min($t - 1, 2)]
                Write-Host ("  {0}: {1}; nova tentativa em {2} s." -f $modelo, $(if ($status) { "HTTP $status" } else { 'tempo esgotado' }), $espera)
                Start-Sleep -Seconds $espera
                continue
            }
            throw ("Falha na API do Gemini ({0}, HTTP {1}): {2}" -f $modelo, $status, $msg)
        } finally { $chave = $null; $cab = $null }
    }
}

# ---------------------------------------------------------------- WAV
function Read-Wav([byte[]] $b) {
    if ($b.Length -ge 12 -and [Text.Encoding]::ASCII.GetString($b, 0, 4) -eq 'RIFF' -and [Text.Encoding]::ASCII.GetString($b, 8, 4) -eq 'WAVE') {
        $pos = 12; $fmt = $null; $dados = $null
        while ($pos + 8 -le $b.Length) {
            $id = [Text.Encoding]::ASCII.GetString($b, $pos, 4)
            $tam = [BitConverter]::ToUInt32($b, $pos + 4)
            $ini = $pos + 8; $resto = $b.Length - $ini
            if ($tam -gt $resto) { $tam = $resto }
            if ($id -eq 'fmt ') {
                $fmt = [pscustomobject]@{ Formato = [BitConverter]::ToUInt16($b, $ini); Canais = [BitConverter]::ToUInt16($b, $ini + 2); Taxa = [BitConverter]::ToUInt32($b, $ini + 4); Bits = [BitConverter]::ToUInt16($b, $ini + 14) }
            } elseif ($id -eq 'data') {
                if ($tam -eq 0) { $tam = $resto }
                $dados = New-Object byte[] $tam; [Array]::Copy($b, $ini, $dados, 0, $tam)
            }
            $pos = $ini + $tam + ($tam % 2)
        }
        if (-not $fmt -or -not $dados) { throw "WAV sem os blocos fmt e data." }
        if ($fmt.Formato -ne 1) { throw "WAV não é PCM (formato $($fmt.Formato))." }
        return [pscustomobject]@{ Canais = [int]$fmt.Canais; Taxa = [int]$fmt.Taxa; Bits = [int]$fmt.Bits; Pcm = $dados }
    }
    [pscustomobject]@{ Canais = 1; Taxa = 24000; Bits = 16; Pcm = $b }
}

function Write-Wav([string] $caminho, [int] $canais, [int] $taxa, [int] $bits, [byte[]] $pcm) {
    $blockAlign = [int]($canais * $bits / 8)
    $ms = New-Object IO.MemoryStream; $w = New-Object IO.BinaryWriter($ms)
    $w.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $w.Write([uint32](36 + $pcm.Length)); $w.Write([Text.Encoding]::ASCII.GetBytes('WAVE'))
    $w.Write([Text.Encoding]::ASCII.GetBytes('fmt ')); $w.Write([uint32]16); $w.Write([uint16]1); $w.Write([uint16]$canais)
    $w.Write([uint32]$taxa); $w.Write([uint32]($taxa * $blockAlign)); $w.Write([uint16]$blockAlign); $w.Write([uint16]$bits)
    $w.Write([Text.Encoding]::ASCII.GetBytes('data')); $w.Write([uint32]$pcm.Length); $w.Write($pcm); $w.Flush()
    $bytes = $ms.ToArray()
    if ($caminho) { [IO.File]::WriteAllBytes($caminho, $bytes) }
    return $bytes
}

# Trechos de silêncio de um PCM 16 bits mono: janelas de 50 ms com RMS abaixo de 1% do fundo de escala.
function Get-TrechosSilencio([byte[]] $pcm, [int] $taxa, [double] $minSeg = 0.25) {
    $amostras = [int]($pcm.Length / 2); $jan = [int]($taxa * 0.05)
    $shorts = [int16[]]::new($amostras)          # (o New-Object short[] não existe no Windows PowerShell 5.1, que monta o vídeo)
    [Buffer]::BlockCopy($pcm, 0, $shorts, 0, $amostras * 2)
    $sil = New-Object bool[] ([math]::Floor($amostras / $jan))
    for ($w = 0; $w -lt $sil.Length; $w++) {
        $soma = 0.0; $ini = $w * $jan
        for ($j = $ini; $j -lt $ini + $jan; $j += 4) { $v = [double]$shorts[$j]; $soma += $v * $v }
        $sil[$w] = [math]::Sqrt($soma / ($jan / 4)) -lt 327
    }
    $trechos = New-Object System.Collections.Generic.List[object]
    $w = 0
    while ($w -lt $sil.Length) {
        if ($sil[$w]) {
            $a = $w; while ($w -lt $sil.Length -and $sil[$w]) { $w++ }
            $dur = ($w - $a) * 0.05
            if ($dur -ge $minSeg) { $trechos.Add([pscustomobject]@{ Inicio = $a * 0.05; Fim = $w * 0.05; Duracao = [math]::Round($dur, 2) }) }
        } else { $w++ }
    }
    [pscustomobject]@{ Duracao = [math]::Round($amostras / $taxa, 2); Trechos = $trechos.ToArray(); Janelas = $sil }
}

# Trechos em que a saída está muda e a origem tem som (os dois em PCM 16 bits mono, na mesma taxa): silêncio de
# $minSeg ou mais na saída em que a origem tem som por pelo menos metade de $minSeg. Serve para conferir o som de um
# vídeo contra o áudio que entrou nele.
function Get-TrechosMudos([byte[]] $origem, [byte[]] $saida, [int] $taxa, [double] $minSeg = 1.0) {
    $som = (Get-TrechosSilencio $origem $taxa 0.05).Janelas
    @((Get-TrechosSilencio $saida $taxa $minSeg).Trechos | Where-Object {
            $a = [int][math]::Round($_.Inicio / 0.05); $b = [math]::Min([int][math]::Round($_.Fim / 0.05), $som.Length); $n = 0
            for ($w = $a; $w -lt $b; $w++) { if (-not $som[$w]) { $n++ } }
            $n * 0.05 -ge $minSeg / 2 })
}

# Divisa de slides dentro de um pedido com vários: para cada divisa, a posição esperada pela proporção de
# caracteres; escolhe o silêncio mais longo numa janela em volta dela. Sem silêncio na janela, fica a estimativa.
function Get-DivisasDoGrupo([byte[]] $pcm, [int] $taxa, [int[]] $caracteresPorSlide) {
    $an = Get-TrechosSilencio $pcm $taxa 0.25
    $total = ($caracteresPorSlide | Measure-Object -Sum).Sum
    $divisas = @(); $acum = 0; $anterior = 0.0
    for ($k = 0; $k -lt $caracteresPorSlide.Count - 1; $k++) {
        $acum += $caracteresPorSlide[$k]
        $esperado = $an.Duracao * $acum / $total
        # A proporção de caracteres erra até ~2 s (teste de 17/11/2026); janela de ±max(3 s, 3%) e, dentro dela,
        # o silêncio mais longo com uma pequena penalidade pela distância, para não pular para uma pausa natural longe.
        $raio = [math]::Max(3.0, 0.03 * $an.Duracao)
        $cands = @($an.Trechos | Where-Object { $_.Inicio -gt 0.2 -and $_.Fim -lt $an.Duracao - 0.2 -and [math]::Abs((($_.Inicio + $_.Fim) / 2) - $esperado) -le $raio -and (($_.Inicio + $_.Fim) / 2) -gt $anterior + 1 })
        if ($cands.Count -gt 0) {
            $melhor = $cands | Sort-Object { $_.Duracao - 0.1 * [math]::Abs((($_.Inicio + $_.Fim) / 2) - $esperado) } -Descending | Select-Object -First 1
            $t = ($melhor.Inicio + $melhor.Fim) / 2
            $divisas += [pscustomobject]@{ Segundo = [math]::Round($t, 2); Esperado = [math]::Round($esperado, 2); Silencio = $melhor.Duracao; Fonte = 'silencio' }
        } else {
            $t = $esperado
            $divisas += [pscustomobject]@{ Segundo = [math]::Round($t, 2); Esperado = [math]::Round($esperado, 2); Silencio = 0; Fonte = 'estimada' }
        }
        $anterior = $t
    }
    [pscustomobject]@{ Duracao = $an.Duracao; Divisas = $divisas }
}

# Palavras de um texto para comparar a fala com o roteiro: minúsculas, sem acento e sem pontuação. -SemNumeros tira as
# palavras de número e desfaz as contrações, porque a transcrição escreve os números em algarismos.
$script:NumerosPt = @('zero','um','uma','dois','duas','tres','quatro','cinco','seis','sete','oito','nove','dez','onze','doze','treze','quatorze','catorze','quinze','dezesseis','dezessete','dezoito','dezenove','vinte','trinta','quarenta','cinquenta','sessenta','setenta','oitenta','noventa','cem','cento','duzentos','duzentas','trezentos','trezentas','quatrocentos','quatrocentas','quinhentos','quinhentas','seiscentos','seiscentas','setecentos','setecentas','oitocentos','oitocentas','novecentos','novecentas','mil','milhao','milhoes','ponto','e')
$script:Contracoes = @{ 'pra' = 'para'; 'pro' = 'para o'; 'ta' = 'esta'; 'to' = 'estou' }
function Get-Palavras([string] $s, [switch] $SemNumeros) {
    $s = ($s -replace '<[^>]+>', ' ').ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    $s = -join ($s.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })
    $p = @(($s -replace '[^a-z0-9]+', ' ').Split(' ', [StringSplitOptions]::RemoveEmptyEntries))
    if ($SemNumeros) { $p = @($p | ForEach-Object { if ($script:Contracoes.ContainsKey($_)) { $script:Contracoes[$_].Split(' ') } else { $_ } } | Where-Object { $_ -notmatch '^\d+$' -and $_ -notin $script:NumerosPt }) }
    $p
}

# Alinha as palavras do roteiro com as ditas (distância de edição, com a volta): para cada palavra do roteiro, o índice
# da palavra dita que ficou no lugar dela (igual ou trocada pela transcrição), ou -1 se ela falta no áudio.
function Get-Alinhamento([string[]] $ref, [string[]] $hip) {
    $n = $ref.Count; $m = $hip.Count; $w = $m + 1
    $d = [int[]]::new(($n + 1) * $w); $de = [byte[]]::new(($n + 1) * $w)   # de: 0 = par (igual ou trocada), 1 = falta no audio, 2 = sobra no audio
    for ($j = 1; $j -le $m; $j++) { $d[$j] = $j; $de[$j] = 2 }
    for ($i = 1; $i -le $n; $i++) {
        $a = ($i - 1) * $w; $b = $i * $w; $r = $ref[$i - 1]
        $d[$b] = $i; $de[$b] = 1
        for ($j = 1; $j -le $m; $j++) {
            $c = $d[$a + $j - 1]; if ($r -cne $hip[$j - 1]) { $c++ }
            $k = 0
            if ($d[$a + $j] + 1 -lt $c) { $c = $d[$a + $j] + 1; $k = 1 }
            if ($d[$b + $j - 1] + 1 -lt $c) { $c = $d[$b + $j - 1] + 1; $k = 2 }
            $d[$b + $j] = $c; $de[$b + $j] = $k
        }
    }
    $par = [int[]]::new($n); $i = $n; $j = $m
    while ($i -gt 0) {
        switch ($de[$i * $w + $j]) {
            0 { $i--; $j--; $par[$i] = $j }
            1 { $i--; $par[$i] = -1 }
            2 { $j-- }
        }
    }
    , $par
}

# Fala do roteiro que ficou sem voz. Em 12/12/2026 o Gemini deixou de fora as 69 palavras de um slide, o wer total (0,179)
# ficou abaixo do alerta e o vídeo mostrou o slide por 1,3 s. Devolve cada slide que perdeu mais da metade das palavras,
# ou ao menos metade de uma sequência de -MinSequencia palavras do roteiro seguidas sem voz (a ponta que encosta no slide
# vizinho não conta), com o começo do trecho que faltou.
# ponytail: slide de menos de 4 palavras que sumiu inteiro passa; repetição sem pulo fica com o alerta do wer total.
function Get-FalasPuladas($Segmentos, [string] $Transcricao, [int] $MinSequencia = 12) {
    $ref = [Collections.Generic.List[string]]::new(); $slideDe = [Collections.Generic.List[int]]::new()
    foreach ($s in @($Segmentos)) { foreach ($p in @(Get-Palavras ([string]$s.texto) -SemNumeros)) { $ref.Add($p); $slideDe.Add([int]$s.slide) } }
    if (-not $ref.Count) { return }
    $r = $ref.ToArray(); $h = @(Get-Palavras $Transcricao -SemNumeros)
    $par = Get-Alinhamento $r $h
    # dita = alinhada com uma palavra igual: a voz que repete outro trecho no lugar do slide nao conta como fala dele
    $dita = [bool[]]::new($r.Count); for ($x = 0; $x -lt $r.Count; $x++) { $dita[$x] = $par[$x] -ge 0 -and $r[$x] -ceq $h[$par[$x]] }
    $total = @{}; $falta = @{}; $inicio = @{}; $longa = @{}   # por slide; inicio: onde comeca o trecho sem voz que ele perdeu
    for ($x = $r.Count - 1; $x -ge 0; $x--) { $sl = $slideDe[$x]; $total[$sl] = 1 + $total[$sl]; if (-not $dita[$x]) { $falta[$sl] = 1 + $falta[$sl]; $inicio[$sl] = $x } }
    $k = 0
    while ($k -lt $r.Count) {
        if ($dita[$k]) { $k++; continue }
        $a = $k; while ($k -lt $r.Count -and -not $dita[$k]) { $k++ }
        if ($k - $a -lt $MinSequencia) { continue }
        $parte = @{}; for ($x = $a; $x -lt $k; $x++) { $parte[$slideDe[$x]] = 1 + $parte[$slideDe[$x]] }
        for ($x = $a; $x -lt $k; $x++) { $sl = $slideDe[$x]; if ($parte[$sl] * 2 -ge $MinSequencia -and -not $longa[$sl]) { $longa[$sl] = $true; $inicio[$sl] = $x } }
    }
    foreach ($s in @($Segmentos)) {
        $sl = [int]$s.slide; $f = [int]$falta[$sl]
        if ($longa[$sl] -or ($f -ge 4 -and $f * 2 -gt [int]$total[$sl])) {
            $x = $inicio[$sl]
            [pscustomobject]@{ Slide = $sl; Palavras = [int]$total[$sl]; SemVoz = $f; Trecho = $r[$x..([math]::Min($x + 5, $r.Count - 1))] -join ' ' }
        }
    }
}

Export-ModuleMember -Function Get-ModelosTtsReserva, Get-TipoFalhaVoz, Test-EstiloPorAnotacao, Assert-ModeloGeminiTts, Assert-AudioGemini, Get-ChaveGemini, Get-ChavesGemini, Get-RotuloChaveGemini, Use-ChaveGemini, Use-ProximaChaveGemini, Reset-ChavesGemini, Get-DiaDaCota, Add-RegistroUso, Get-RegistroUso, Get-UsoDoDia, Get-SaldoDoDia, Wait-IntervaloMinimo, Get-Info429, Invoke-Gemini, Read-Wav, Write-Wav, Get-TrechosSilencio, Get-TrechosMudos, Get-DivisasDoGrupo, Get-Palavras, Get-Alinhamento, Get-FalasPuladas
