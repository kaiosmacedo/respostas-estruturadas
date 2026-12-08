<#
.SYNOPSIS
  Confere o áudio de gerar_audio_gemini.ps1: medidas locais por slide e uma transcrição do áudio inteiro.

.DESCRIPTION
  - Medidas locais, sem a API, por slide (pelo manifesto): duração, fala por segundo, maior pausa interna e
    silêncio no fim do último slide (corte).
  - Transcrição: o áudio inteiro, reduzido a 12 kHz, vai em pedaços de até -MaxSegPorPedido (480 s, perto de
    15 MB por pedido, abaixo do teto de 20 MB), cortados no início de um slide. Um resumo de 7 minutos é 1 pedido.
    Compara com o roteiro: wer (por palavra) e wer_texto (sem as palavras de número e com as contrações
    desfeitas, porque a transcrição escreve os números em algarismos). O gemini-3.5-transcribe devolve, no mesmo pedido,
    o início de cada palavra ("palavras" em conferencia-audio.json), que o vídeo usa para trocar o foco junto com a fala.
  - Cota: mesmas regras do gerador (GeminiAudio.psm1); se a cota do dia do modelo acabar, passa para os de
    -ModelosReserva. Cache da transcrição pelo SHA-256 do pedaço.
  -SemTranscricao faz só as medidas locais.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [string] $ModeloTranscricao = 'gemini-3.5-transcribe',
    [string[]] $ModelosReserva = @('gemini-3.8-flash', 'gemini-3.5-flash'),
    [int] $MaxSegPorPedido = 480,
    [int] $IntervaloMinSeg = 20,
    [switch] $SemTranscricao
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'GeminiAudio.psm1') -Force

$NumerosPt = @('zero','um','uma','dois','duas','tres','quatro','cinco','seis','sete','oito','nove','dez','onze','doze','treze','quatorze','catorze','quinze','dezesseis','dezessete','dezoito','dezenove','vinte','trinta','quarenta','cinquenta','sessenta','setenta','oitenta','noventa','cem','cento','duzentos','duzentas','trezentos','trezentas','quatrocentos','quatrocentas','quinhentos','quinhentas','seiscentos','seiscentas','setecentos','setecentas','oitocentos','oitocentas','novecentos','novecentas','mil','milhao','milhoes','ponto','e')
$Contracoes = @{ 'pra' = 'para'; 'pro' = 'para o'; 'ta' = 'esta'; 'to' = 'estou' }
function Get-Palavras([string] $s, [switch] $SemNumeros) {
    $s = ($s -replace '<[^>]+>', ' ').ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    $s = -join ($s.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })
    $p = @(($s -replace '[^a-z0-9]+', ' ').Split(' ', [StringSplitOptions]::RemoveEmptyEntries))
    if ($SemNumeros) { $p = @($p | ForEach-Object { if ($Contracoes.ContainsKey($_)) { $Contracoes[$_].Split(' ') } else { $_ } } | Where-Object { $_ -notmatch '^\d+$' -and $_ -notin $NumerosPt }) }
    $p
}
function Get-Wer([string[]] $ref, [string[]] $hip) {
    $n = $ref.Count; $m = $hip.Count; $ant = 0..$m
    for ($i = 1; $i -le $n; $i++) {
        $cur = New-Object int[] ($m + 1); $cur[0] = $i
        for ($j = 1; $j -le $m; $j++) { $c = if ($ref[$i - 1] -eq $hip[$j - 1]) { 0 } else { 1 }; $cur[$j] = [math]::Min([math]::Min($ant[$j] + 1, $cur[$j - 1] + 1), $ant[$j - 1] + $c) }
        $ant = $cur
    }
    if ($n -eq 0) { 0 } else { [math]::Round($ant[$m] / $n, 3) }
}
function Get-Diferencas([string[]] $ref, [string[]] $hip) {
    @(Compare-Object $ref $hip | ForEach-Object { if ($_.SideIndicator -eq '<=') { "roteiro: $($_.InputObject)" } else { "áudio: $($_.InputObject)" } })
}

$rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
$man = Get-Content -LiteralPath (Join-Path $Saida 'manifesto-audio.json') -Raw -Encoding utf8 | ConvertFrom-Json
Assert-AudioGemini -Manifesto $man -Pasta $Saida
$wav = Read-Wav ([IO.File]::ReadAllBytes((Join-Path $Saida $man.arquivo)))
if ($wav.Bits -ne 16 -or $wav.Canais -ne 1) { throw "Esperava WAV mono de 16 bits." }
$bps = $wav.Taxa * 2

# ---------------------------------------------------------------- medidas locais por slide
$slides = @($man.slides)
$porSlide = for ($i = 0; $i -lt $slides.Count; $i++) {
    $s = $slides[$i]
    $ini = [int]([math]::Floor($s.inicio_s * $wav.Taxa)) * 2
    $len = [int]([math]::Floor($s.duracao_s * $wav.Taxa)) * 2
    $len = [math]::Min($len, $wav.Pcm.Length - $ini)
    $pcm = New-Object byte[] $len; [Array]::Copy($wav.Pcm, $ini, $pcm, 0, $len)
    $an = Get-TrechosSilencio $pcm $wav.Taxa 0.25
    $internos = @($an.Trechos | Where-Object { $_.Inicio -gt 0.1 -and $_.Fim -lt $an.Duracao - 0.1 })
    $fim = @($an.Trechos | Where-Object { $_.Fim -ge $an.Duracao - 0.06 }) | Select-Object -Last 1
    $texto = ($rot.segmentos | Where-Object slide -eq $s.slide | Select-Object -First 1).texto
    $pal = @(Get-Palavras $texto).Count
    [ordered]@{
        slide = $s.slide; titulo = $s.titulo; duracao_s = $s.duracao_s; palavras = $pal
        palavras_por_s = [math]::Round($pal / [math]::Max($s.duracao_s, 0.1), 2)
        maior_pausa_interna_s = if ($internos.Count) { ($internos | Measure-Object Duracao -Maximum).Maximum } else { 0 }
        silencio_fim_s = if ($fim) { $fim.Duracao } else { 0 }
        divisa = $s.divisa
    }
}
foreach ($x in $porSlide) { Write-Host ("slide {0,2}: {1,6} s, {2} pal/s, pausa máx {3} s{4}" -f $x.slide, $x.duracao_s, $x.palavras_por_s, $x.maior_pausa_interna_s, $(if ($x.divisa) { ", divisa: $($x.divisa)" } else { '' })) }

# ---------------------------------------------------------------- transcrição do áudio inteiro
$resultadoTx = $null
$palavras = [Collections.Generic.List[object]]::new()   # cada palavra dita e o segundo em que começa, no áudio inteiro
if (-not $SemTranscricao) {
    # 12 kHz: média de pares de amostras (24 kHz) ou do fator inteiro que levar perto de 12 kHz.
    $fator = [math]::Max(1, [int][math]::Floor($wav.Taxa / 12000))
    $taxa12 = [int]($wav.Taxa / $fator)
    $n = [int]($wav.Pcm.Length / 2)
    $orig = New-Object short[] $n; [Buffer]::BlockCopy($wav.Pcm, 0, $orig, 0, $n * 2)
    $m = [int][math]::Floor($n / $fator)
    $red = New-Object short[] $m
    for ($i = 0; $i -lt $m; $i++) { $acc = 0; for ($j = 0; $j -lt $fator; $j++) { $acc += $orig[$i * $fator + $j] }; $red[$i] = [short]($acc / $fator) }
    $pcm12 = New-Object byte[] ($m * 2); [Buffer]::BlockCopy($red, 0, $pcm12, 0, $m * 2)

    # Pedaços de até MaxSegPorPedido, cortados no início de um slide.
    $pedacos = @(); $iniPedaco = 0.0; $slidesPedaco = @()
    foreach ($s in $slides) {
        if ($slidesPedaco.Count -gt 0 -and ($s.inicio_s + $s.duracao_s - $iniPedaco) -gt $MaxSegPorPedido) {
            $pedacos += [pscustomobject]@{ Inicio = $iniPedaco; Fim = $s.inicio_s; Slides = $slidesPedaco }
            $iniPedaco = $s.inicio_s; $slidesPedaco = @()
        }
        $slidesPedaco += $s.slide
    }
    $pedacos += [pscustomobject]@{ Inicio = $iniPedaco; Fim = $m / $taxa12; Slides = $slidesPedaco }
    Write-Host ("Transcrição: {0} pedido(s) ao {1} (reservas: {2})." -f $pedacos.Count, $ModeloTranscricao, ($ModelosReserva -join ', '))

    $modelos = @($ModeloTranscricao) + @($ModelosReserva | Where-Object { $_ -and $_ -ne $ModeloTranscricao })
    $iModelo = 0
    $dirCache = (New-Item -ItemType Directory -Force -Path (Join-Path $Saida 'conferencia')).FullName
    $textos = @(); $modelosTx = @()
    for ($q = 0; $q -lt $pedacos.Count; $q++) {
        $pal = @()
        $pd = $pedacos[$q]
        $a = [int]($pd.Inicio * $taxa12) * 2; $b = [math]::Min([int]($pd.Fim * $taxa12) * 2, $pcm12.Length)
        $trecho = New-Object byte[] ($b - $a); [Array]::Copy($pcm12, $a, $trecho, 0, $b - $a)
        $wavTrecho = Write-Wav $null 1 $taxa12 16 $trecho
        $sha = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($wavTrecho)).ToLowerInvariant()
        $cache = Join-Path $dirCache ('T{0:D2}.json' -f ($q + 1))
        $tx = $null
        # cache sem "palavras" e de antes do tempo por palavra (05/12/2026): transcreve de novo, uma vez
        if (Test-Path $cache) { $c = Get-Content $cache -Raw -Encoding utf8 | ConvertFrom-Json; if ($c.pedaco_sha256 -eq $sha -and $c.PSObject.Properties['palavras']) { $tx = $c.texto; $pal = @($c.palavras | Where-Object { $_ }); $modelosTx += $c.modelo; Write-Host ("  pedaço {0}: em cache" -f ($q + 1)) } }
        while (-not $tx) {
            $mod = $modelos[$iModelo]
            Write-Host ("  pedaço {0} (slides {1}, {2:N1} MB): transcrevendo com o {3}" -f ($q + 1), ($pd.Slides -join ', '), ($wavTrecho.Length / 1MB), $mod)
            $corpo = @{ model = $mod; input = @(
                @{ type = 'text'; text = 'Transcreva literalmente a fala deste áudio, em português do Brasil. Responda só com a transcrição, sem comentários.' },
                @{ type = 'audio'; data = [Convert]::ToBase64String($wavTrecho); mime_type = 'audio/wav' }) }
            # O modelo de transcrição dá também o início de cada palavra, no mesmo pedido: é por ele que o foco do vídeo troca
            # junto com a fala (video\publicar_video.ps1). Os modelos reserva não têm essa opção, e o vídeo volta à estimativa.
            if ($mod -like '*-transcribe') { $corpo.generation_config = @{ transcription_config = @{ language_codes = @('pt-BR'); mode = @{ type = 'verbatim'; timestamp_granularities = @('word') } } } }
            try {
                $r = Invoke-Gemini -Corpo $corpo -Tipo 'transcricao' -IntervaloMinSeg $IntervaloMinSeg -CabecalhosExtras @{ 'Api-Revision' = '2026-05-20' }
                $tx = if ($r.output_text) { [string]$r.output_text } else { @($r.steps | Where-Object { $_.type -eq 'model_output' } | ForEach-Object { $_.content } | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text }) -join ' ' }
                if (-not $tx) { throw "A resposta não trouxe texto." }
                $pal = @($r.steps | Where-Object { $_.type -eq 'model_output' } | ForEach-Object { $_.content } | ForEach-Object { $_.annotations } |
                    Where-Object { $_.type -eq 'word_info' -and $_.start_offset } | ForEach-Object { [ordered]@{ w = [string]$_.text; s = [double]($_.start_offset -replace 's$', '') } })
                [ordered]@{ pedaco_sha256 = $sha; modelo = $mod; slides = $pd.Slides; texto = $tx; palavras = $pal } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $cache -Encoding utf8
                $modelosTx += $mod
            } catch {
                if ($_.Exception.GetType().Name -ne 'CotaDiariaEsgotada') { throw }
                Write-Host ("  {0}" -f $_.Exception.Message)
                $iModelo++
                if ($iModelo -ge $modelos.Count) { throw "Sem cota hoje nos modelos de transcrição ($($modelos -join ', ')). As medidas locais acima valem; rode de novo depois que a cota voltar." }
                Write-Host ("  Passando para o modelo reserva {0}." -f $modelos[$iModelo])
            }
        }
        $textos += $tx.Trim()
        foreach ($p in $pal) { $palavras.Add([ordered]@{ w = [string]$p.w; s = [math]::Round($pd.Inicio + [double]$p.s, 2) }) }
    }
    $txTotal = $textos -join ' '
    $refTotal = ($rot.segmentos | ForEach-Object texto) -join ' '
    $resultadoTx = [ordered]@{
        pedidos = $pedacos.Count
        modelos = @($modelosTx | Select-Object -Unique)
        wer = Get-Wer (Get-Palavras $refTotal) (Get-Palavras $txTotal)
        wer_texto = Get-Wer (Get-Palavras $refTotal -SemNumeros) (Get-Palavras $txTotal -SemNumeros)
        diferencas_texto = Get-Diferencas (Get-Palavras $refTotal -SemNumeros) (Get-Palavras $txTotal -SemNumeros)
        transcricao = $txTotal
    }
    Write-Host ("Palavras com tempo: {0}{1}" -f $palavras.Count, $(if (-not $palavras.Count) { ' (o foco do vídeo sai pela estimativa)' }))
    Write-Host ("Transcrição: wer {0}, sem números {1}; diferenças: {2}" -f $resultadoTx.wer, $resultadoTx.wer_texto, $(if ($resultadoTx.diferencas_texto.Count) { $resultadoTx.diferencas_texto -join ' | ' } else { 'nenhuma' }))
}

[ordered]@{
    observacao = 'wer: diferença por palavra contra o roteiro (0 = igual). wer_texto: o mesmo sem as palavras de número e com as contrações desfeitas. Medidas por slide sem a API.'
    gerado_em = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ssK')
    audio_sha256 = $man.sha256
    slides = @($porSlide)
    transcricao = $resultadoTx
    palavras = $palavras.ToArray()
} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $Saida 'conferencia-audio.json') -Encoding utf8
