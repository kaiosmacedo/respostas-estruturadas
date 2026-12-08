<#
.SYNOPSIS
  Converte um WAV em M4A (AAC) com o codificador do próprio Windows (Windows.Media.Transcoding), sem instalar nada.
.NOTES
  Roda no PowerShell 7 (pwsh) e no Windows PowerShell 5.1 (powershell.exe):
  pwsh -NoProfile -File converter_m4a.ps1 -Entrada <wav> -Saida <m4a> [-Bitrate 96000]
  Só o 5.1 carrega o WinRT: no pwsh, o script se chama de novo no powershell.exe e devolve o código de saída dele.
#>
param(
    [Parameter(Mandatory)] [string] $Entrada,
    [Parameter(Mandatory)] [string] $Saida,
    [int] $Bitrate = 96000,
    [string] $ManifestoGemini
)
$ErrorActionPreference = 'Stop'
if (-not $ManifestoGemini) { $ManifestoGemini = Join-Path (Split-Path -Parent ([IO.Path]::GetFullPath($Entrada))) 'manifesto-audio.json' }
Import-Module (Join-Path $PSScriptRoot 'GeminiAudio.psm1') -Force
$origemGemini = Get-Content -LiteralPath $ManifestoGemini -Raw -Encoding utf8 | ConvertFrom-Json
Assert-AudioGemini -Manifesto $origemGemini -Pasta (Split-Path -Parent $ManifestoGemini)
$arquivoGemini = Join-Path (Split-Path -Parent $ManifestoGemini) $origemGemini.arquivo
if ((Resolve-Path -LiteralPath $Entrada).Path -ne (Resolve-Path -LiteralPath $arquivoGemini).Path) { throw 'A entrada da conversão difere do áudio Gemini verificado.' }
if ($PSVersionTable.PSEdition -eq 'Core') {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Entrada $Entrada -Saida $Saida -Bitrate $Bitrate -ManifestoGemini $ManifestoGemini
    exit $LASTEXITCODE
}
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$metodos = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$asTaskOp = $metodos | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$asTaskProg = $metodos | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1' } | Select-Object -First 1
function Esperar($op, [type] $tipo) { $t = $asTaskOp.MakeGenericMethod($tipo).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result }

[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Storage.StorageFolder, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime]
[void][Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime]

$entradaAbs = (Resolve-Path -LiteralPath $Entrada).Path
$saidaAbs = [IO.Path]::GetFullPath($Saida)
$arqIn = Esperar ([Windows.Storage.StorageFile]::GetFileFromPathAsync($entradaAbs)) ([Windows.Storage.StorageFile])
$pasta = Esperar ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync([IO.Path]::GetDirectoryName($saidaAbs))) ([Windows.Storage.StorageFolder])
$arqOut = Esperar ($pasta.CreateFileAsync([IO.Path]::GetFileName($saidaAbs), [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])

$perfil = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateM4a([Windows.Media.MediaProperties.AudioEncodingQuality]::Medium)
$perfil.Audio.ChannelCount = 1
$perfil.Audio.Bitrate = $Bitrate
$tr = New-Object Windows.Media.Transcoding.MediaTranscoder
$prep = Esperar ($tr.PrepareFileTranscodeAsync($arqIn, $arqOut, $perfil)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
if (-not $prep.CanTranscode) { throw "O Windows não conseguiu preparar a conversão: $($prep.FailureReason)" }
$t = $asTaskProg.MakeGenericMethod([double]).Invoke($null, @($prep.TranscodeAsync())); $t.Wait(-1) | Out-Null
$info = Get-Item -LiteralPath $saidaAbs
"M4A: {0} ({1:N0} bytes)" -f $info.FullName, $info.Length
