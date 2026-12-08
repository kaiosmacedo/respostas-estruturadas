<#
.SYNOPSIS
  Monta um MP4 com páginas de um PDF e um áudio: cada quadro mostra uma página, de um instante até o próximo.
  Usa só o Windows (Windows.Data.Pdf e Windows.Media.Editing), sem instalar nada.
.NOTES
  pwsh -NoProfile -File gerar_video.ps1 -Pdf <pdf> -Audio <m4a ou wav> -Tempos <linha-do-tempo.json> -Saida <mp4>
  A linha do tempo: { "duracao_s": 536.4, "quadros": [ { "pagina": 1, "inicio_s": 0 }, { "pagina": 2, "inicio_s": 32.25 } ] }
  Os quadros vêm em ordem de tempo; a mesma página pode voltar. Quem monta a linha do tempo da skill é o publicar_video.ps1.
  Prefira o WAV como áudio e os inícios em múltiplos de 0,1 s (a grade dos 10 quadros por segundo). No fim, o script
  confere a voz do MP4 contra o áudio de entrada e recusa o vídeo que saiu com um trecho mudo.
  Só o Windows PowerShell 5.1 carrega o WinRT: no pwsh, o script se chama de novo no powershell.exe.
#>
param(
    [Parameter(Mandatory)] [string] $Pdf,
    [Parameter(Mandatory)] [string] $Audio,
    [Parameter(Mandatory)] [string] $Tempos,
    [Parameter(Mandatory)] [string] $Saida,
    [int] $Largura = 1920,
    [int] $Quadros = 10          # quadros por segundo: a imagem é parada, 10 basta e rende rápido
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -eq 'Core') {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Pdf $Pdf -Audio $Audio -Tempos $Tempos -Saida $Saida -Largura $Largura -Quadros $Quadros
    exit $LASTEXITCODE
}
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$metodos = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
function MetodoAsTask([string] $tipo) { $metodos | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq $tipo } | Select-Object -First 1 }
function Esperar($op, [type] $tipo) { $t = (MetodoAsTask 'IAsyncOperation`1').MakeGenericMethod($tipo).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result }
function EsperarAcao($op) { (MetodoAsTask 'IAsyncAction').Invoke($null, @($op)).Wait(-1) | Out-Null }

[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Storage.StorageFolder, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
[void][Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.BackgroundAudioTrack, Windows.Media.Editing, ContentType = WindowsRuntime]
[void][Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime]
[void][Windows.Media.Transcoding.TranscodeFailureReason, Windows.Media.Transcoding, ContentType = WindowsRuntime]
# as listas do WinRT chegam ao PowerShell como objeto COM, sem o Add: chama pela interface
function Juntar($lista, [type] $tipo, $item) { [Collections.Generic.ICollection`1].MakeGenericType($tipo).GetMethod('Add').Invoke($lista, @($item)) }
function Arquivo([string] $caminho) { Esperar ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path -LiteralPath $caminho).Path)) ([Windows.Storage.StorageFile]) }

$linha = Get-Content -LiteralPath $Tempos -Raw -Encoding utf8 | ConvertFrom-Json
$qs = @($linha.quadros)
if ($qs.Count -eq 0) { throw 'A linha do tempo não tem quadros.' }
$doc = Esperar ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync((Arquivo $Pdf))) ([Windows.Data.Pdf.PdfDocument])

$saidaAbs = [IO.Path]::GetFullPath($Saida)
$pastaSaida = [IO.Path]::GetDirectoryName($saidaAbs)
$pastaPng = Join-Path $pastaSaida 'video-paginas'
New-Item -ItemType Directory -Force -Path $pastaPng | Out-Null

$comp = New-Object Windows.Media.Editing.MediaComposition
$altura = 0; $pngs = @{}
for ($k = 0; $k -lt $qs.Count; $k++) {
    $p = [int]$qs[$k].pagina
    if ($p -lt 1 -or $p -gt $doc.PageCount) { throw "A linha do tempo pede a página $p e o PDF tem $($doc.PageCount)." }
    if (-not $pngs[$p]) {
        # página -> PNG, uma vez por página
        $pagina = $doc.GetPage($p - 1)
        if (-not $altura) { $altura = [int]([math]::Round($Largura * $pagina.Size.Height / $pagina.Size.Width / 2) * 2) }   # par, como o H.264 pede
        $op = New-Object Windows.Data.Pdf.PdfPageRenderOptions; $op.DestinationWidth = $Largura; $op.DestinationHeight = $altura
        $fluxo = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        EsperarAcao ($pagina.RenderToStreamAsync($fluxo, $op))
        $pngs[$p] = Join-Path $pastaPng ('p{0:d3}.png' -f $p)
        $leitura = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($fluxo.GetInputStreamAt(0))
        $fs = [IO.File]::Create($pngs[$p]); $leitura.CopyTo($fs); $fs.Close()
    }
    # o quadro fica na tela do início dele até o início do próximo (o último, até o fim do áudio)
    $fim = if ($k + 1 -lt $qs.Count) { [double]$qs[$k + 1].inicio_s } else { [double]$linha.duracao_s }
    $seg = $fim - [double]$qs[$k].inicio_s
    if ($seg -le 0) { throw "O quadro $($k + 1) da linha do tempo não tem duração (começa em $($qs[$k].inicio_s) s)." }
    Juntar $comp.Clips ([Windows.Media.Editing.MediaClip]) (Esperar ([Windows.Media.Editing.MediaClip]::CreateFromImageFileAsync((Arquivo $pngs[$p]), [TimeSpan]::FromSeconds($seg))) ([Windows.Media.Editing.MediaClip]))
}
Juntar $comp.BackgroundAudioTracks ([Windows.Media.Editing.BackgroundAudioTrack]) (Esperar ([Windows.Media.Editing.BackgroundAudioTrack]::CreateFromFileAsync((Arquivo $Audio))) ([Windows.Media.Editing.BackgroundAudioTrack]))

$perfil = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp4([Windows.Media.MediaProperties.VideoEncodingQuality]::HD1080p)
$perfil.Video.Width = $Largura; $perfil.Video.Height = $altura
$perfil.Video.FrameRate.Numerator = $Quadros; $perfil.Video.FrameRate.Denominator = 1
$perfil.Video.Bitrate = 350000          # medido: com 120 kbps o texto pequeno borra na troca de página; com 350 fica nítido (uns 3,6 MB por minuto)
$pasta = Esperar ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync($pastaSaida)) ([Windows.Storage.StorageFolder])
$arqOut = Esperar ($pasta.CreateFileAsync([IO.Path]::GetFileName($saidaAbs), [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
$render = $comp.RenderToFileAsync($arqOut, [Windows.Media.Editing.MediaTrimmingPreference]::Precise, $perfil)
$t = (MetodoAsTask 'IAsyncOperationWithProgress`2').MakeGenericMethod([Windows.Media.Transcoding.TranscodeFailureReason], [double]).Invoke($null, @($render)); $t.Wait(-1) | Out-Null
if ("$($t.Result)" -ne 'None') { throw "O Windows não conseguiu montar o vídeo: $($t.Result)" }

# Confere a voz do MP4 contra o áudio que entrou. Medido em 04/12/2026: com um M4A de entrada, o montador do Windows deixou
# a faixa muda durante um quadro inteiro (5,6 s num vídeo de 8 min; outro quadro, com outros tempos), sem acusar erro.
# Com o WAV de entrada não aconteceu em 3 de 3, e por isso o publicar.ps1 manda o WAV; a conferência fica para o caso de voltar.
function ParaWav([string] $de, [string] $para) {
    $p = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateWav([Windows.Media.MediaProperties.AudioEncodingQuality]::Low)
    $p.Audio.ChannelCount = 1; $p.Audio.SampleRate = 8000; $p.Audio.BitsPerSample = 16; $p.Audio.Bitrate = 128000
    $onde = Esperar ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync([IO.Path]::GetDirectoryName($para))) ([Windows.Storage.StorageFolder])
    $dest = Esperar ($onde.CreateFileAsync([IO.Path]::GetFileName($para), [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
    $prep = Esperar ((New-Object Windows.Media.Transcoding.MediaTranscoder).PrepareFileTranscodeAsync((Arquivo $de), $dest, $p)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
    if (-not $prep.CanTranscode) { throw "Não consegui ler o som de $([IO.Path]::GetFileName($de)) para conferir: $($prep.FailureReason)" }
    (MetodoAsTask 'IAsyncActionWithProgress`1').MakeGenericMethod([double]).Invoke($null, @($prep.TranscodeAsync())).Wait(-1) | Out-Null
    , (Read-Wav ([IO.File]::ReadAllBytes($para))).Pcm
}
[void][Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime]
Import-Module (Join-Path $PSScriptRoot '..\audio\GeminiAudio.psm1') -Force
$mudos = @(Get-TrechosMudos (ParaWav $Audio (Join-Path $pastaPng 'entrada.wav')) (ParaWav $saidaAbs (Join-Path $pastaPng 'saida.wav')) 8000)
Remove-Item -LiteralPath $pastaPng -Recurse -Force
if ($mudos.Count) {
    Remove-Item -LiteralPath $saidaAbs -Force
    throw ("O vídeo saiu com a voz muda em {0} trecho(s): {1}. O áudio de entrada está inteiro; o defeito é do montador do Windows. Passe o WAV no lugar do M4A, ou mude um corte da linha do tempo em 0,1 s e rode de novo." -f $mudos.Count, (($mudos | ForEach-Object { '{0:0.0} a {1:0.0} s' -f $_.Inicio, $_.Fim }) -join ', '))
}
$info = Get-Item -LiteralPath $saidaAbs
"MP4: {0} ({1:N0} bytes, {2} quadros, {3:mm\:ss})" -f $info.FullName, $info.Length, $qs.Count, $comp.Duration
