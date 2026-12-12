<#
.SYNOPSIS
  Gera o resumo em áudio de uma apresentação com a API de fala do Gemini (TTS), poupando a cota gratuita.

.DESCRIPTION
  Lê um roteiro JSON (um segmento por slide) e junta slides seguidos em pedidos de até -MaxCaracteres
  (3.000 por padrão, uns 3 minutos de fala): um resumo de 11 slides sai em 3 pedidos, não em 11.
  Dentro de um pedido, os slides são separados por uma pausa longa, e a divisa de cada slide é achada
  no silêncio mais longo perto da posição esperada; o manifesto diz se a divisa veio do silêncio ou da estimativa.

  Cota gratuita (ver GeminiAudio.psm1):
  - cada pedido vai para uso-gemini.jsonl; o script mostra o uso do dia antes de começar;
  - intervalo mínimo entre pedidos ao mesmo modelo (-IntervaloMinSeg, 20 s);
  - limite por minuto: espera o que a API pede;
  - cota do dia esgotada: passa para o próximo modelo, que tem cota própria. A ordem é o modelo do roteiro, os
    modelos_reserva dele e depois a lista da skill (Get-ModelosTtsReserva, no GeminiAudio.psm1). Só para, dizendo
    quando a cota volta, depois de todos recusarem. Os pedidos prontos ficam em cache.
  - o modelo recusou o pedido (HTTP 400 ou 404) ou falhou depois das novas tentativas (5xx), ou a resposta veio sem
    áudio: passa para o próximo da mesma lista (Get-TipoFalhaVoz), desde o kit 0.55.1. Chave errada e o resto param.

  Cache em <Saida>\grupos: refazer só pede o grupo cujo texto, voz ou estilo mudou.
  A chave vem de GEMINI_API_KEY e não é gravada. O texto vai para o Google: sem nome nem valores de cliente.

.EXAMPLE
  .\gerar_audio_gemini.ps1 -Roteiro ..\audio\roteiro-audio.json -Saida ..\audio
.EXAMPLE
  .\gerar_audio_gemini.ps1 -Roteiro ..\audio\roteiro-audio.json -Saida ..\audio -Planejar   # mostra os pedidos, sem chamar a API
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [string] $Modelo,
    [string[]] $ModelosReserva,
    [string] $Voz,
    [string] $Estilo,
    [int] $PausaMs = -1,
    [int] $MaxCaracteres = 3000,
    [switch] $PorSlide,
    [int] $IntervaloMinSeg = 20,
    [switch] $Planejar,
    [switch] $SoMontar
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'GeminiAudio.psm1') -Force

function Get-Sha256Text([string] $s) { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($s))).ToLowerInvariant() }
function Get-Sha256Bytes([byte[]] $b) { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($b)).ToLowerInvariant() }

# ---------------------------------------------------------------- roteiro e grupos
$rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
if (-not $Modelo) { $Modelo = $rot.modelo }
if (-not $PSBoundParameters.ContainsKey('ModelosReserva')) { $ModelosReserva = @($rot.modelos_reserva) + @(Get-ModelosTtsReserva) }
if (-not $Voz) { $Voz = $rot.voz }
if (-not $Estilo) { $Estilo = $rot.estilo }
if ($PausaMs -lt 0) { $PausaMs = if ($null -ne $rot.pausa_ms) { [int]$rot.pausa_ms } else { 900 } }
$modelos = @(@($Modelo) + @($ModelosReserva) | Where-Object { $_ } | Select-Object -Unique)
foreach ($modeloTts in $modelos) { Assert-ModeloGeminiTts $modeloTts }
$segs = @($rot.segmentos)
if ($segs.Count -eq 0) { throw "Roteiro sem segmentos." }

$grupos = @(); $atual = @(); $soma = 0
foreach ($s in $segs) {
    $n = $s.texto.Length
    if ($atual.Count -gt 0 -and ($PorSlide -or $soma + $n -gt $MaxCaracteres)) { $grupos += , $atual; $atual = @(); $soma = 0 }
    $atual += $s; $soma += $n
}
if ($atual.Count) { $grupos += , $atual }

$Saida = (New-Item -ItemType Directory -Force -Path $Saida).FullName
$dirGrupos = (New-Item -ItemType Directory -Force -Path (Join-Path $Saida 'grupos')).FullName

$plano = for ($g = 0; $g -lt $grupos.Count; $g++) {
    $gr = @($grupos[$g])
    $texto = ($gr | ForEach-Object { $_.texto.Trim() }) -join ' <long pause> '
    $chave = Get-Sha256Text ("{0}|{1}|{2}" -f $Voz, $Estilo, $texto)
    $nome = 'G{0:D2}' -f ($g + 1)
    $meta = Join-Path $dirGrupos "$nome.json"
    $emCache = $false
    if ((Test-Path $meta) -and (Test-Path (Join-Path $dirGrupos "$nome.wav"))) {
        $m = Get-Content $meta -Raw -Encoding utf8 | ConvertFrom-Json
        $hashCache = (Get-FileHash -LiteralPath (Join-Path $dirGrupos "$nome.wav") -Algorithm SHA256).Hash.ToLowerInvariant()
        $emCache = ($m.entrada_sha256 -eq $chave) -and ($m.modelo -in $modelos) -and
            ($m.provedor -ceq 'gemini') -and ($m.api -ceq 'https://generativelanguage.googleapis.com/v1beta/interactions') -and
            [bool]$m.interacao_id -and ($m.wav_sha256 -ceq $hashCache)
    }
    [pscustomobject]@{ Nome = $nome; Slides = $gr; Texto = $texto; Chave = $chave; EmCache = $emCache }
}

Write-Host ("Roteiro: {0} slides em {1} pedido(s) de até {2} caracteres; {3} já em cache. Modelos: {4}." -f $segs.Count, $plano.Count, $MaxCaracteres, @($plano | Where-Object EmCache).Count, ($modelos -join ' > '))
$uso = @(Get-UsoDoDia)
if ($uso.Count) { Write-Host "Uso do dia da cota ($(Get-DiaDaCota), meia-noite do Pacífico):"; $uso | ForEach-Object { Write-Host ("  {0}: {1} pedidos ({2} aceitos, {3} recusados){4}" -f $_.Modelo, $_.Pedidos, $_.Aceitos, $_.Recusados, $(if ($_.TetoDiarioVisto) { "; teto diário visto: $($_.TetoDiarioVisto)" } else { '' })) } }
foreach ($p in $plano) { Write-Host ("  {0}: slides {1} ({2} caracteres){3}" -f $p.Nome, (($p.Slides | ForEach-Object slide) -join ', '), $p.Texto.Length, $(if ($p.EmCache) { ' - em cache' } else { '' })) }
if ($Planejar) { return }

# ---------------------------------------------------------------- pedidos
# Se o registro já mostra que a cota do dia de um modelo não cabe nos pedidos que faltam, começa no próximo,
# para o áudio sair com um modelo só. O registro só conhece os pedidos feitos por estes scripts.
$iModelo = 0
$pendentes = @($plano | Where-Object { -not $_.EmCache }).Count
if ($pendentes -gt 0 -and -not $SoMontar) {
    for ($i = 0; $i -lt $modelos.Count; $i++) {
        $u = $uso | Where-Object Modelo -eq $modelos[$i] | Select-Object -First 1
        $teto = if ($u) { $u.TetoDiarioVisto } else { $null }
        $recusouHoje = $u -and ($u.Recusados -gt 0) -and $teto
        if ($teto -and ($recusouHoje -or ($u.Aceitos + $pendentes -gt $teto))) {
            Write-Host ("  {0}: a cota do dia (teto {1}) não cabe nos {2} pedido(s) que faltam; usando o próximo da lista." -f $modelos[$i], $teto, $pendentes)
            continue
        }
        $iModelo = $i; break
    }
}
foreach ($p in $plano) {
    if ($p.EmCache) { continue }
    if ($SoMontar) { throw "Falta o grupo $($p.Nome) para montar sem a API." }
    while ($true) {
        $mod = $modelos[$iModelo]
        Write-Host ("[{0}] slides {1}: pedindo o áudio ao {2}" -f $p.Nome, (($p.Slides | ForEach-Object slide) -join ', '), $mod)
        # o estilo vai como anotação nos 3.8; os modelos mais antigos recusam a anotação e recebem o estilo no texto
        $conteudo = if (Test-EstiloPorAnotacao $mod) { @{ type = 'text'; text = $p.Texto; annotations = @(@{ type = 'speech_metadata'; style = $Estilo }) } }
                    else { @{ type = 'text'; text = "Read aloud. Style: $Estilo`n`n$($p.Texto)" } }
        $corpo = @{
            model = $mod
            input = @(@{ type = 'user_input'; content = @($conteudo) })
            response_format = @{ type = 'audio' }
            generation_config = @{ speech_config = @(@{ voice = $Voz }) }
        }
        try {
            $t0 = Get-Date
            $r = Invoke-Gemini -Corpo $corpo -Tipo 'tts' -Caracteres $p.Texto.Length -IntervaloMinSeg $IntervaloMinSeg
            $audio = @($r.steps | Where-Object { $_.type -eq 'model_output' } | ForEach-Object { $_.content } | Where-Object { $_.type -eq 'audio' }) | Select-Object -Last 1
            if (-not $audio -or -not $audio.data) { throw "A resposta não trouxe áudio." }
            if (-not $r.id) { throw 'A resposta Gemini não trouxe o identificador da interação.' }
            $wav = Read-Wav ([Convert]::FromBase64String($audio.data))
            $bytesGrupo = Write-Wav (Join-Path $dirGrupos "$($p.Nome).wav") $wav.Canais $wav.Taxa $wav.Bits $wav.Pcm
            [ordered]@{ grupo = $p.Nome; slides = @($p.Slides | ForEach-Object slide); provedor = 'gemini'; api = 'https://generativelanguage.googleapis.com/v1beta/interactions'; interacao_id = [string]$r.id; modelo = $mod; voz = $Voz; entrada_sha256 = $p.Chave; wav_sha256 = Get-Sha256Bytes $bytesGrupo; segundos_api = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1) } |
                ConvertTo-Json | Set-Content -LiteralPath (Join-Path $dirGrupos "$($p.Nome).json") -Encoding utf8
            break
        } catch {
            $tipoFalha = Get-TipoFalhaVoz $_.Exception
            if (-not $tipoFalha) { throw }
            Write-Host ("  {0}" -f $_.Exception.Message)
            $iModelo++
            if ($iModelo -ge $modelos.Count) {
                if ($tipoFalha -eq 'cota') { throw ("Sem cota hoje em nenhum modelo da lista ({0}). Os grupos prontos ficaram em cache; rode de novo depois que a cota voltar ({1})." -f ($modelos -join ', '), $_.Exception.Volta) }
                throw ("Nenhum modelo da lista ({0}) atendeu o pedido do grupo {1}. Os grupos prontos ficaram em cache. Último erro: {2}" -f ($modelos -join ', '), $p.Nome, $_.Exception.Message)
            }
            Write-Host ("  Passando para o modelo reserva {0}{1}." -f $modelos[$iModelo], $(if ($tipoFalha -eq 'cota') { ', com cota própria' } else { ': o anterior falhou num erro que não é de cota' }))
        }
    }
}

# ---------------------------------------------------------------- montagem
$partes = foreach ($p in $plano) {
    $m = Get-Content (Join-Path $dirGrupos "$($p.Nome).json") -Raw -Encoding utf8 | ConvertFrom-Json
    $bytes = [IO.File]::ReadAllBytes((Join-Path $dirGrupos "$($p.Nome).wav"))
    [pscustomobject]@{ Plano = $p; Meta = $m; Wav = (Read-Wav $bytes); Sha = (Get-Sha256Bytes $bytes) }
}
$ref = $partes[0].Wav
foreach ($x in $partes) { if ($x.Wav.Taxa -ne $ref.Taxa -or $x.Wav.Bits -ne 16 -or $x.Wav.Canais -ne 1) { throw "O grupo $($x.Plano.Nome) veio em formato diferente ($($x.Wav.Taxa) Hz, $($x.Wav.Bits) bits, $($x.Wav.Canais) canais)." } }
$bps = $ref.Taxa * 2
$pausa = New-Object byte[] ([int]([math]::Round($ref.Taxa * $PausaMs / 1000)) * 2)

$ms = New-Object IO.MemoryStream
$indiceSlides = @(); $indiceGrupos = @()
$k = 0
foreach ($x in $partes) {
    $k++
    $inicioGrupo = $ms.Length / $bps
    $slidesGr = @($x.Plano.Slides)
    $div = Get-DivisasDoGrupo $x.Wav.Pcm $ref.Taxa ([int[]]@($slidesGr | ForEach-Object { $_.texto.Length }))
    $cortes = @(0.0) + @($div.Divisas | ForEach-Object Segundo) + @($div.Duracao)
    for ($j = 0; $j -lt $slidesGr.Count; $j++) {
        $ini = $inicioGrupo + $cortes[$j]
        $indiceSlides += [ordered]@{
            slide = $slidesGr[$j].slide
            titulo = $slidesGr[$j].titulo
            inicio = '{0:mm\:ss}' -f [timespan]::FromSeconds([math]::Floor($ini))
            inicio_s = [math]::Round($ini, 2)
            duracao_s = [math]::Round($cortes[$j + 1] - $cortes[$j], 2)
            grupo = $x.Plano.Nome
            divisa = if ($j -eq 0) { 'inicio do pedido' } else { $div.Divisas[$j - 1].Fonte }
        }
    }
    $indiceGrupos += [ordered]@{ grupo = $x.Plano.Nome; slides = @($slidesGr | ForEach-Object slide); modelo = $x.Meta.modelo; inicio_s = [math]::Round($inicioGrupo, 2); duracao_s = $div.Duracao; wav_sha256 = $x.Sha; divisas = $div.Divisas }
    $ms.Write($x.Wav.Pcm, 0, $x.Wav.Pcm.Length)
    if ($k -lt $partes.Count) { $ms.Write($pausa, 0, $pausa.Length) }
}
$pcmTotal = $ms.ToArray()
$nomeFinal = if ($rot.titulo) { "$($rot.titulo).wav" } else { 'resumo-em-audio.wav' }
$caminhoFinal = Join-Path $Saida $nomeFinal
$bytesFinal = Write-Wav $caminhoFinal 1 $ref.Taxa 16 $pcmTotal
$duracao = $pcmTotal.Length / $bps
$modelosUsados = @($partes | ForEach-Object { $_.Meta.modelo } | Select-Object -Unique)

[ordered]@{
    provedor = 'gemini'
    arquivo = $nomeFinal
    bytes = $bytesFinal.Length
    sha256 = Get-Sha256Bytes $bytesFinal
    duracao_s = [math]::Round($duracao, 2)
    duracao = '{0:mm\:ss}' -f [timespan]::FromSeconds([math]::Round($duracao))
    formato = "WAV PCM $($ref.Taxa) Hz, 16 bits, mono"
    modelos = $modelosUsados
    voz = $Voz
    estilo = $Estilo
    pedidos = $plano.Count
    max_caracteres = $MaxCaracteres
    pausa_entre_pedidos_ms = $PausaMs
    api = 'https://generativelanguage.googleapis.com/v1beta/interactions'
    interacoes = @($partes | ForEach-Object { $_.Meta.interacao_id })
    roteiro = (Resolve-Path -LiteralPath $Roteiro).Path
    roteiro_sha256 = Get-Sha256Bytes ([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Roteiro).Path))
    gerado_em = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ssK')
    slides = $indiceSlides
    grupos = $indiceGrupos
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $Saida 'manifesto-audio.json') -Encoding utf8

if ($modelosUsados.Count -gt 1) { Write-Host ("Atenção: o áudio mistura modelos ({0}) porque a cota de um acabou; a voz é a mesma, mas o timbre pode variar entre os trechos." -f ($modelosUsados -join ', ')) }
$estimadas = @($indiceSlides | Where-Object { $_.divisa -eq 'estimada' })
if ($estimadas.Count) { Write-Host ("Atenção: o início dos slides {0} foi estimado pela proporção do texto, sem silêncio claro." -f (($estimadas | ForEach-Object slide) -join ', ')) }
Write-Host ("Áudio: {0} ({1}, {2:N0} bytes, {3} pedido(s))" -f $caminhoFinal, ('{0:mm\:ss}' -f [timespan]::FromSeconds([math]::Round($duracao))), $bytesFinal.Length, $plano.Count)
