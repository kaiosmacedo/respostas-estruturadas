# O video da skill num comando: roteiro usado + PDF de quadros + audio do Gemini ja conferido -> MP4.
# Monta a linha do tempo (video\linha-do-tempo.json) e chama o gerar_video.ps1:
#   - cada slide e cada foco do slide ("focos": alvo + frac, que o publicar.ps1 tira dos marcadores {alvo} da fala) entram
#     quando a voz comeca a primeira palavra deles, um instante antes. O tempo de cada palavra vem da transcricao da
#     conferencia (conferencia-audio.json, gemini-3.5-transcribe com tempo por palavra), alinhada com a fala do roteiro;
#   - sem tempo por palavra (conferencia antiga ou feita por um modelo reserva), vale a estimativa: posicao proporcional
#     ao texto, ajustada para a pausa da voz mais proxima. Ela errava ate 4,7 s (medido em 05/12/2026): a linha final diz
#     qual dos dois valeu;
#   - todo corte cai na grade de 0,1 s dos 10 quadros por segundo (fora dela, o MP4 ganha um quadro de 0,03 s).
# Medido em 05/12/2026 (Agentes sempre ligados, 3min36, 51 focos), contra o alinhamento forcado local (WhisperX): o tempo
# por palavra do Gemini difere em 0,04 s na mediana e 0,19 s no maximo. A estimativa deixava 17 focos a mais de 0,5 s.
# -Audio: o WAV do manifesto. Com o M4A, o montador do Windows ja deixou a voz muda durante um quadro (ver gerar_video.ps1).
# -SoLinha: so a linha do tempo, sem o MP4 (o testar.ps1 confere a sincronia assim).
# Uso: pwsh -NoProfile -File publicar_video.ps1 -Roteiro <roteiro.usado.json> -Quadros <pdf de quadros> -Audio <wav> -Manifesto <manifesto-audio.json> -Saida <mp4> [-SoLinha]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Quadros,
    [Parameter(Mandatory)] [string] $Audio,
    [Parameter(Mandatory)] [string] $Manifesto,
    [Parameter(Mandatory)] [string] $Saida,
    [switch] $SoLinha
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\audio\GeminiAudio.psm1') -Force
$segs = @((Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json).segmentos)
$man = Get-Content -LiteralPath $Manifesto -Raw -Encoding utf8 | ConvertFrom-Json
$tempos = @($man.slides | Sort-Object { [int]$_.slide })
if ($tempos.Count -ne $segs.Count) { throw "O roteiro tem $($segs.Count) slides e o audio tem $($tempos.Count) trechos." }
$antes = 0.1   # o quadro troca um instante antes da palavra: o olho chega junto com a voz

function Normal([string] $w) {
    $w = $w.ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    (-join ($w.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })) -replace '[^a-z0-9]', ''
}
# Inicio de cada palavra do roteiro: alinha as palavras do roteiro com as ditas (distancia de edicao, com a volta). A palavra
# que a transcricao escreveu diferente ("Anthropic" -> "antropic") fica com o tempo da que a substituiu; a que nao aparece,
# com o da seguinte. Devolve $null se menos de 80% das palavras casarem: transcricao que nao e desta fala nao serve.
function TempoDasPalavras([string[]] $ref, [object[]] $ditas) {
    $hip = @($ditas | ForEach-Object { Normal ([string]$_.w) })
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
    $t = [double[]]::new($n); $iguais = 0; $i = $n; $j = $m
    while ($i -gt 0) {
        switch ($de[$i * $w + $j]) {
            0 { $t[$i - 1] = [double]$ditas[$j - 1].s; if ($ref[$i - 1] -ceq $hip[$j - 1]) { $iguais++ }; $i--; $j-- }
            1 { $t[$i - 1] = [double]::NaN; $i-- }
            2 { $j-- }
        }
    }
    if ($iguais -lt 0.8 * $n) { return $null }
    $prox = [double]::NaN
    for ($i = $n - 1; $i -ge 0; $i--) { if ([double]::IsNaN($t[$i])) { $t[$i] = $prox } else { $prox = $t[$i] } }
    for ($i = 1; $i -lt $n; $i++) { if ([double]::IsNaN($t[$i])) { $t[$i] = $t[$i - 1] } }   # o fim que faltou
    , $t
}

# palavras do roteiro, slide a slide: $iPal[slide][k] = indice da primeira palavra pronunciavel a partir da palavra k do slide
$ref = [Collections.Generic.List[string]]::new(); $iPal = @{}
for ($i = 0; $i -lt $segs.Count; $i++) {
    $ws = @(([string]$segs[$i].texto) -split '\s+' | Where-Object { $_ })
    $idx = [int[]]::new($ws.Count + 1)
    for ($k = 0; $k -lt $ws.Count; $k++) { $idx[$k] = $ref.Count; $nw = Normal $ws[$k]; if ($nw) { $ref.Add($nw) } }
    $idx[$ws.Count] = $ref.Count
    $iPal[$i] = $idx
}
$conf = Join-Path (Split-Path -Parent $Manifesto) 'conferencia-audio.json'
$ditas = if (Test-Path -LiteralPath $conf) { @((Get-Content -LiteralPath $conf -Raw -Encoding utf8 | ConvertFrom-Json).palavras | Where-Object { $_ }) } else { @() }
$tPal = if ($ditas.Count -and $ref.Count) { TempoDasPalavras $ref.ToArray() $ditas } else { $null }
# o instante da palavra k do slide i (a primeira pronunciavel dali em diante), ou NaN
function TempoDe([int] $i, [int] $k) {
    $idx = $iPal[$i]; $p = $idx[[math]::Min($k, $idx.Length - 1)]
    if ($p -ge $tPal.Count -or ($i + 1 -lt $segs.Count -and $p -ge $iPal[$i + 1][0])) { return [double]::NaN }
    $tPal[$p] - $antes
}

# sem tempo por palavra: as pausas da voz, para o foco cair numa pausa e nao no meio de uma palavra
$pausas = @(); $curtas = @()
if (-not $tPal -and ($segs | Where-Object { $_.focos })) {
    $wav = Read-Wav ([IO.File]::ReadAllBytes((Join-Path (Split-Path -Parent $Manifesto) $man.arquivo)))
    $curtas = @((Get-TrechosSilencio $wav.Pcm $wav.Taxa 0.15).Trechos)   # a partir de 0,15 s: pausa de virgula e de dois-pontos
    $pausas = @($curtas | Where-Object { $_.Duracao -ge 0.3 })           # 0,3 s: fim de frase
}
# a pausa da lista que termina mais perto de $t, dentro do slide
function PausaPerto($lista, [double] $t, [double] $raio, [double] $t0, [double] $t1) {
    $lista | Where-Object { [math]::Abs($_.Fim - $t) -le $raio -and $_.Fim -gt $t0 + 0.3 -and $_.Fim -lt $t1 - 0.3 } |
        Sort-Object { [math]::Abs($_.Fim - $t) } | Select-Object -First 1
}

$lista = [Collections.Generic.List[object]]::new(); $pagina = 0; $nFocos = 0; $anterior = 0.0   # ($quadros nao serve de nome: e o parametro -Quadros)
for ($i = 0; $i -lt $segs.Count; $i++) {
    $t0 = [double]$tempos[$i].inicio_s
    $t1 = if ($i + 1 -lt $tempos.Count) { [double]$tempos[$i + 1].inicio_s } else { [double]$man.duracao_s }
    $ts = if ($i -eq 0) { 0.0 } elseif ($tPal) { TempoDe $i 0 } else { $t0 }
    if ([double]::IsNaN($ts)) { $ts = $t0 }
    $ts = [math]::Max($ts, $anterior); $anterior = $ts
    $pagina++; $lista.Add([pscustomobject]@{ pagina = $pagina; inicio_s = [math]::Round($ts, 1); slide = $i + 1; foco = '' })
    $texto = [string]$segs[$i].texto
    foreach ($f in @($segs[$i].focos)) {
        if (-not $f) { continue }
        $pagina++; $nFocos++
        $t = [double]::NaN
        if ($tPal) {
            # a palavra do marcador: as palavras do texto antes da posicao dele
            $k = @($texto.Substring(0, [math]::Min($texto.Length, [int][math]::Round([double]$f.frac * $texto.Length))) -split '\s+' | Where-Object { $_ }).Count
            $t = if ($k -eq 0) { $ts } else { TempoDe $i $k }
        }
        if ([double]::IsNaN($t)) {
            $t = $t0 + [double]$f.frac * ($t1 - $t0)
            if ([double]$f.frac -le 0) { $t = $ts }      # marcador no comeco da fala: o slide ja entra com o foco
            else {
                $p = PausaPerto $pausas $t 1.5 $t0 $t1
                if (-not $p) { $p = PausaPerto $curtas $t 1.0 $t0 $t1 }
                if ($p) { $t = $p.Fim - 0.1 }             # um instante antes de a voz retomar
            }
        }
        $t = [math]::Max($t, $anterior); $anterior = $t
        $lista.Add([pscustomobject]@{ pagina = $pagina; inicio_s = [math]::Round($t, 1); slide = $i + 1; foco = [string]$f.alvo })
    }
}
# quadro que duraria menos de 0,3 s sai (ex.: o slide inteiro antes de um foco que comeca junto com a fala)
$linha = @(for ($k = 0; $k -lt $lista.Count; $k++) {
        if ($k + 1 -lt $lista.Count -and $lista[$k + 1].inicio_s - $lista[$k].inicio_s -lt 0.29) { $lista[$k + 1].inicio_s = $lista[$k].inicio_s; continue }
        $lista[$k] })
$arqLinha = Join-Path (Split-Path -Parent $Quadros) 'linha-do-tempo.json'
[ordered]@{ duracao_s = [double]$man.duracao_s; quadros = $linha } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $arqLinha -Encoding utf8
$modo = if ($tPal) { 'focos pelo tempo das palavras' } elseif ($nFocos) { 'focos estimados, sem tempo por palavra' } else { 'sem focos' }
if ($SoLinha) { "Linha do tempo: $arqLinha ($($linha.Count) quadros, $modo)"; return }

$log = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'gerar_video.ps1') -Pdf $Quadros -Audio $Audio -Tempos $arqLinha -Saida $Saida 2>&1 | ForEach-Object { "$_" })
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Saida)) { throw ('O video nao saiu. ' + (($log | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' | ')) }
"{0} MB, {1} slides, {2} focos, {3}" -f [math]::Round((Get-Item -LiteralPath $Saida).Length / 1MB), $segs.Count, $nFocos, $modo
