# Instala a skill respostas-estruturadas desta pasta no Claude Code e, se ele existir, no Codex.
# Uso: pwsh -NoProfile -ExecutionPolicy Bypass -File instalar.ps1 [-Destino <pasta das skills do Claude>] [-DestinoCodex <pasta>] [-SemCodex]
# - Copia a pasta para <skills>\respostas-estruturadas. Uma versao anterior vai para %LOCALAPPDATA%\respostas-estruturadas\anteriores,
#   e o registro de uso da cota do Gemini dela continua na nova.
# - Desbloqueia os scripts (o Windows marca o que veio da internet, e o PowerShell recusaria rodar).
# - Nao mexe em pasta que seja atalho (link) para outro lugar: e de outro kit, e o script para.
# - Nao pede chave nem instala programas: isso e do conferir.ps1 e do guardar-chave.ps1.
param(
    [string] $Destino = (Join-Path $HOME '.claude\skills'),
    [string] $DestinoCodex = (Join-Path $HOME '.codex\skills'),
    [switch] $SemCodex
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$origem = $PSScriptRoot
$nome = 'respostas-estruturadas'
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
"OK: $versao"
$feitos | ForEach-Object { "  $_" }
'Proximo passo: rodar o conferir.ps1 da pasta instalada (ve o que falta, como a chave do Gemini).'
'A skill aparece no Claude Code numa conversa nova (/respostas-estruturadas); no Codex, como $respostas-estruturadas.'
